app = build/nepm.app/Contents
res = $(app)/Resources
bin = $(dir $(shell command -v rxvm))

# Optional sibling checkout. A build without it retains EPM table support.
DSLSH ?= $(HOME)/apps/DSL-Syntax-Highlighter
syntax_objects = build/keywords.o
ifneq ($(wildcard $(DSLSH)/codebuffer/dslsyntax_editor.h),)
syntax_objects += build/dsl.o build/dslsh/libdslsyntax_editor.a
syntax_flags = -DHAVE_DSLSH -DNEPM_RXC='"$(shell command -v rxc)"'
dsl_source = $(DSLSH)/codebuffer
endif

all: $(app)/MacOS/nepm $(res)/nepm.rxbin $(res)/upper.rxbin $(res)/xhost.rxbin
	codesign --force --sign - build/nepm.app

$(app)/MacOS/nepm: main.swift EPM.swift $(syntax_objects) Info.plist Makefile tools/compile-nepm.sh
	mkdir -p $(app)/MacOS $(res)
	cp Info.plist $(app)/
	printf '%s' "$(bin)" > $(res)/toolpath
	printf '%s' "$(CURDIR)" > $(res)/projectpath
	command -v python3 > $(res)/pythonpath
	sh tools/compile-nepm.sh -module-cache-path build/cache -import-objc-header keywords.h main.swift EPM.swift $(syntax_objects) -lc++ -o $@

vpath %.rexx macros
$(res)/%.rxbin: build/%.rxbin
	mkdir -p $(res)
	cp "$<" "$@"

.SECONDARY: build/nepm.rxbin build/upper.rxbin build/xhost.rxbin

.PHONY: run stop restart
stop:
	swift -module-cache-path build/cache tools/stop-nepm.swift

restart: stop
	$(MAKE) run

run: all
	open -n build/nepm.app || $(MAKE) standalone

test: all
	$(app)/MacOS/nepm --test

smoke: all
	cp $(res)/*path $(res)/*.rxbin build/
	sh tools/compile-nepm.sh -module-cache-path build/cache -import-objc-header keywords.h main.swift EPM.swift $(syntax_objects) -lc++ -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist -o build/check
	build/check --smoke

standalone: smoke
	build/check

.PHONY: nx2 test-nx2 nx2-python test-nx2-python
nx2: build/nx2
nx2-python: build/nx2-python build/keywords.dylib build/nepm.rxbin build/upper.rxbin build/xhost.rxbin

build/nx2-python: src/terminal/nx2.py
	mkdir -p build
	install -m 755 "$<" "$@"

build/%.rxbin: %.rexx
	mkdir -p build
	cp "$<" build/$*.rexx
	cd build && rxc $*.rexx && rxas $*.rxas

test-nx2: nx2
	expect tools/test-nx2b.exp nx2

test-nx2-python: nx2-python
	sh tools/test-nx2-python.sh

# Rebuild the shared engine when the optional dependency or compiler changes.
.PHONY: check-config
build/syntax-config: check-config
	mkdir -p build
	printf '%s\n' '$(dsl_source)' "$(shell command -v rxc)" > $@.tmp
	cmp -s $@.tmp $@ || mv $@.tmp $@
	rm -f $@.tmp

build/keywords.o: keywords.cpp keywords.h dsl.h Makefile build/syntax-config
	mkdir -p build
	/usr/bin/clang++ -std=c++17 $(syntax_flags) -Wall -O2 -c keywords.cpp -o $@

build/keywords.dylib: $(syntax_objects)
	/usr/bin/clang++ -dynamiclib $^ -o $@

build/dsl.o: dsl.c dsl.h Makefile build/syntax-config $(wildcard $(DSLSH)/codebuffer/*.h)
	mkdir -p build
	/usr/bin/clang -O2 -Wall -isystem "$(DSLSH)/codebuffer" -c dsl.c -o $@

build/dslsh/libdslsyntax_editor.a: $(wildcard $(DSLSH)/codebuffer/*.[ch])
	cmake -S "$(DSLSH)/codebuffer" -B build/dslsh -DDSLSH_BUILD_TESTS=OFF -DDSLSH_INSTALL=OFF -DCMAKE_BUILD_TYPE=Release
	cmake --build build/dslsh --target dslsyntax_editor --parallel 4

# Parallel Level B editor, with a shared native highlighter.
.PHONY: nx2b nx2b-console test-nx2b
nx2b: build/nx2b
nx2b-console: build/nx2b-console

build/curses-build/rxcurses.rxplugin: tools/build-crxcurses.sh
	sh $<

build/rxnxnative.rxplugin: src/terminal/nxnative.c src/terminal/nxsession.h src/terminal/nxwire.h tools/build-nxnative.sh keywords.h $(syntax_objects)
	sh tools/build-nxnative.sh
	clang++ -bundle build/nxnative.o $(syntax_objects) -lncurses -o $@

build/nx2b.rxbin: src/terminal/curses.crexx src/terminal/files.crexx src/terminal/commands.crexx src/terminal/ring.crexx src/terminal/marks.crexx src/terminal/help.crexx src/terminal/xcommands.crexx src/terminal/nx2b.crexx build/curses-build/rxcurses.rxplugin build/rxnxnative.rxplugin
	cat $(filter %.crexx,$^) > build/nx2b.crexx
	cd build && rxc -i "$$PWD/curses-build;$$PWD" nx2b.crexx && rxas nx2b.rxas

build/nx2b_console.rxbin: src/terminal/console.crexx src/terminal/files.crexx src/terminal/console-main.crexx
	mkdir -p build
	cat $^ > build/nx2b_console.crexx
	cd build && rxc nx2b_console.crexx && rxas nx2b_console.rxas

build/nx2 build/nx2b: src/terminal/nx2b.sh build/nx2b.rxbin build/nxdriver.rxbin build/nxhost
	install -m 755 $< $@

build/nx2b-console: src/terminal/nx2b.sh build/nx2b_console.rxbin
	install -m 755 $< $@

test-nx2b: nx2b nx2b-console
	expect tools/test-nx2b.exp nx2b
	expect tools/test-nx2b.exp nx2b-console

build/nxdriver.rxbin: xhost.rexx
	mkdir -p build
	cp $< build/nxdriver.rexx
	cd build && rxc nxdriver.rexx && rxas nxdriver.rxas

build/nxhost: src/terminal/nxhost.c src/terminal/nxwire.h tools/build-nxnative.sh
	sh tools/build-nxnative.sh host
