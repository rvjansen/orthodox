app = build/nepm.app/Contents
res = $(app)/Resources
bin = $(dir $(shell command -v rxvm))

all: $(app)/MacOS/nepm $(res)/nepm.rxbin $(res)/upper.rxbin $(res)/xhost.rxbin
	codesign --force --sign - build/nepm.app

$(app)/MacOS/nepm: main.swift EPM.swift Info.plist Makefile
	mkdir -p $(app)/MacOS $(res)
	cp Info.plist $(app)/
	printf '%s' "$(bin)" > $(res)/toolpath
	printf '%s' "$(CURDIR)" > $(res)/projectpath
	command -v python3 > $(res)/pythonpath
	swiftc -module-cache-path build/cache main.swift EPM.swift -o $@

vpath %.rexx macros
$(res)/%.rxbin: build/%.rxbin
	mkdir -p $(res)
	cp "$<" "$@"

.SECONDARY: build/nepm.rxbin build/upper.rxbin build/xhost.rxbin

run: all
	open build/nepm.app || $(MAKE) standalone

test: all
	$(app)/MacOS/nepm --test

smoke: all
	cp $(res)/*path $(res)/*.rxbin build/
	swiftc -module-cache-path build/cache main.swift EPM.swift -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker Info.plist -o build/check
	build/check --smoke

standalone: smoke
	build/check

.PHONY: nx2 test-nx2
nx2: build/nepm.rxbin build/upper.rxbin build/xhost.rxbin

build/%.rxbin: %.rexx
	mkdir -p build
	cp "$<" build/$*.rexx
	cd build && rxc $*.rexx && rxas $*.rxas

test-nx2: nx2
	python3 test_nx2.py
