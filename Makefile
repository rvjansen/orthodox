ifeq ($(shell uname -s),Linux)
.DEFAULT_GOAL := nx2
plugin_flags = -shared -pthread
curses_lib = -lncursesw
ifneq ($(shell pkg-config --exists 'gio-2.0 >= 2.40' 2>/dev/null && echo yes),)
nx_appearance_flags = -DNX_HAVE_GIO $(shell pkg-config --cflags gio-2.0)
curses_lib += $(shell pkg-config --libs gio-2.0)
endif
else
plugin_flags = -bundle
curses_lib = -lncurses -framework CoreFoundation
endif

app = build/nepm.app/Contents
res = $(app)/Resources
bin = $(dir $(shell command -v rxvm))

# Optional sibling checkout. A build without it retains EPM table support.
ifeq ($(origin DSLSH),undefined)
DSLSH := $(shell sh tools/dslsh-config.sh checkout)
endif
syntax_parser := $(shell sh tools/dslsh-config.sh parser)
syntax_objects = build/keywords.o
ifneq ($(wildcard $(DSLSH)/codebuffer/dslsyntax_editor.h),)
dsl_source := $(abspath $(DSLSH)/codebuffer)
dsl_build := build/dslsh-$(shell printf '%s' "$(dsl_source)" | cksum | cut -d' ' -f1)
syntax_objects += build/dsl.o $(dsl_build)/libdslsyntax_editor.a
syntax_flags = -DHAVE_DSLSH -DNEPM_RXC='"$(syntax_parser)"'
endif

all: $(app)/MacOS/nxhost $(app)/MacOS/nepm $(res)/nepm.rxbin $(res)/upper.rxbin $(res)/xhost.rxbin
	codesign --force --sign - build/nepm.app

$(app)/MacOS/nepm: main.swift EPM.swift XHost.swift $(syntax_objects) Info.plist Makefile tools/compile-nepm.sh
	mkdir -p $(app)/MacOS $(res)
	cp Info.plist $(app)/
	printf '%s' "$(bin)" > $(res)/toolpath
	printf '%s' "$(CURDIR)" > $(res)/projectpath
	sh tools/compile-nepm.sh -module-cache-path build/cache -import-objc-header keywords.h main.swift EPM.swift XHost.swift $(syntax_objects) -lc++ -o $@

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

test: all test-t2
	$(app)/MacOS/nepm --test

smoke: all
	cp $(res)/*path $(res)/*.rxbin build/
	sh tools/compile-nepm.sh -module-cache-path build/cache -import-objc-header keywords.h main.swift EPM.swift XHost.swift $(syntax_objects) -lc++ -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist -o build/check
	build/check --smoke

standalone: smoke
	build/check

.PHONY: nx2 test-nx2
nx2: build/nx2 build/nx2b
build/%.rxbin: %.rexx
	mkdir -p build
	cp "$<" build/$*.rexx
	cd build && rxc $*.rexx && rxas $*.rxas

test-nx2: nx2
	expect tools/test-nx2b.exp nx2

# Rebuild the shared engine when the optional dependency or compiler changes.
.PHONY: check-config
build/syntax-config: check-config
	mkdir -p build
	printf '%s\n' '$(dsl_source)' "$(syntax_parser)" > $@.tmp
	cmp -s $@.tmp $@ || mv $@.tmp $@
	rm -f $@.tmp

build/keywords.o: keywords.cpp line_filter.inc keywords.h dsl.h Makefile build/syntax-config
	mkdir -p build
	$(CXX) -fPIC -std=c++17 $(syntax_flags) -Wall -O2 -c keywords.cpp -o $@

build/dsl.o: dsl.c dsl.h Makefile build/syntax-config $(wildcard $(DSLSH)/codebuffer/*.h)
	mkdir -p build
	$(CC) -fPIC -O2 -Wall -isystem "$(DSLSH)/codebuffer" -c dsl.c -o $@

ifdef dsl_build
$(dsl_build)/libdslsyntax_editor.a: $(dsl_source)/CMakeLists.txt $(wildcard $(dsl_source)/*.[ch])
	cmake -S "$(DSLSH)/codebuffer" -B $(dsl_build) -DCMAKE_POSITION_INDEPENDENT_CODE=ON -DDSLSH_BUILD_TESTS=OFF -DDSLSH_INSTALL=OFF -DCMAKE_BUILD_TYPE=Release
	cmake --build $(dsl_build) --target dslsyntax_editor --parallel 4
endif

# Parallel Level B editor, with a shared native highlighter.
.PHONY: nx2b nx2b-console test-nx2b
nx2b: build/nx2b
nx2b-console: build/nx2b-console

build/curses-build/rxcurses.rxplugin: tools/build-crxcurses.sh tools/crexx-paths.sh tools/nx2-manifest.h
	sh $<

build/rxnxnative.rxplugin: src/terminal/nxnative.c src/terminal/filelist.h src/terminal/nxsession.h src/terminal/nxwire.h tools/build-nxnative.sh tools/crexx-paths.sh keywords.h $(syntax_objects) tools/nx2-manifest.h
	sh tools/build-nxnative.sh $(nx_appearance_flags)
	$(CXX) $(plugin_flags) build/nxnative.o $(syntax_objects) $(curses_lib) -o $@

# rxas can leave identical bytecode older than a rebuilt plugin.
build/nx2b.rxbin: src/terminal/curses.crexx src/terminal/files.crexx src/terminal/commands.crexx src/terminal/profile.crexx src/terminal/ring.crexx src/terminal/marks.crexx src/terminal/help.crexx src/terminal/xcommands.crexx src/terminal/nx2b.crexx build/curses-build/rxcurses.rxplugin build/rxnxnative.rxplugin tools/nx2-contracts.sh
	sh tools/nx2-contracts.sh
	cat $(filter %.crexx,$^) > build/nx2b.crexx
	cd build && rxc -i "$$PWD/curses-build;$$PWD" nx2b.crexx && rxas nx2b.rxas
	test -s $@ && touch -c $@

build/nx2b_console.rxbin: src/terminal/console.crexx src/terminal/files.crexx src/terminal/console-main.crexx
	mkdir -p build
	cat $^ > build/nx2b_console.crexx
	cd build && rxc nx2b_console.crexx && rxas nx2b_console.rxas
	test -s $@ && touch -c $@

ifeq ($(shell uname -s),Darwin)
all: nx2 t2
forge_bin := $(dir $(realpath $(shell command -v rxc)))
forge_inputs := $(addprefix $(forge_bin),rxforge librxstdlib_forge.a librxvml.a providers/rxfs.a)
build/nx2: build/nx2b.rxbin src/terminal/macmain.c tools/forge-nx2.sh tools/crexx-paths.sh $(syntax_objects) $(forge_inputs) | build/nxdriver.rxbin build/nxhost
	sh tools/forge-nx2.sh $(syntax_objects)

build/nx2b: build/nx2
	install -m 755 $< $@
else
build/nx2 build/nx2b: src/terminal/nx2b.sh build/nx2b.rxbin build/nxdriver.rxbin build/nxhost
	install -m 755 $< $@

endif

build/nx2b-console: src/terminal/nx2b.sh build/nx2b_console.rxbin
	install -m 755 $< $@

test-nx2b: nx2b nx2b-console
	expect tools/test-nx2b.exp nx2b
	expect tools/test-nx2b.exp nx2b-console

build/nxdriver.rxbin: xhost.rexx
	mkdir -p build
	cp $< build/nxdriver.rexx
	cd build && rxc nxdriver.rexx && rxas nxdriver.rxas

build/nxhost: src/terminal/nxhost.c src/terminal/nxwire.h tools/build-nxnative.sh tools/crexx-paths.sh
	sh tools/build-nxnative.sh host

$(app)/MacOS/nxhost: build/nxhost
	mkdir -p $(app)/MacOS
	install -m 755 $< $@

.PHONY: nepm-helper
nepm-helper: build/nepm-helper build/nxhost build/xhost.rxbin build/nepm.rxbin
build/helper-keywords.o: keywords.cpp line_filter.inc keywords.h
	mkdir -p build
	$(CXX) -std=c++17 -O2 -c keywords.cpp -o $@

build/nepm-helper: gui/main.swift XHost.swift EPM.swift build/helper-keywords.o Makefile
	mkdir -p build
	swiftc -module-cache-path build/cache -DNEPM_HELPER -import-objc-header keywords.h gui/main.swift XHost.swift EPM.swift build/helper-keywords.o $(if $(filter Linux,$(shell uname -s)),-lstdc++,-lc++) -o $@

.PHONY: dslsh
dslsh:
	sh tools/setup-dslsh.sh

.PHONY: t2 test-t2
t2: build/t2
build/t2.rxbin: src/terminal/console.crexx src/terminal/files.crexx src/terminal/t2-files.crexx src/terminal/t2-keys.crexx src/terminal/t2-search.crexx src/terminal/t2-screen.crexx src/terminal/t2-edit.crexx src/terminal/t2-main.crexx
	mkdir -p build
	cat $^ > build/t2.crexx
	cd build && rxc t2.crexx && rxas t2.rxas
	test -s $@ && touch -c $@
build/t2: src/terminal/t2.sh build/t2.rxbin
	install -m 755 $< $@
test-t2: t2
	expect tools/test-t2.exp
