SHELL := /bin/bash
APP := build/DevCopyKeys.app
ARCH_FLAGS :=
BIN := $(APP)/Contents/MacOS/DevCopyKeys
LABEL := local.yuhao7370.DevCopyKeys
AGENT := resources/$(LABEL).plist
INSTALLED := $(DESTDIR)/Applications/DevCopyKeys.app
LOGIN := $(DESTDIR)$(HOME)/Library/LaunchAgents/$(LABEL).plist

.PHONY: all build check release install login disable-login uninstall
all: check

build: $(BIN)

$(BIN): src/DevCopyKeys.m resources/Info.plist Makefile
	mkdir -p "$(APP)/Contents/MacOS"
	cp resources/Info.plist "$(APP)/Contents/Info.plist"
	xcrun clang $(ARCH_FLAGS) -Wall -O2 -fobjc-arc -framework AppKit -framework ApplicationServices -framework Carbon "$<" -o "$@"
	codesign --force --sign - "$(APP)"

check: build
	plutil -lint "$(APP)/Contents/Info.plist" "$(AGENT)"
	test "$$(plutil -extract CFBundleIdentifier raw -o - "$(APP)/Contents/Info.plist")" = "$(LABEL)"
	test "$$(plutil -extract Label raw -o - "$(AGENT)")" = "$(LABEL)"
	test "$$(plutil -extract ProgramArguments.2 raw -o - "$(AGENT)")" = "/Applications/DevCopyKeys.app"
	codesign --verify --strict "$(APP)"

release:
	bash scripts/package.sh

install: check
	@if [[ -e "$(INSTALLED)" || -L "$(INSTALLED)" ]]; then echo "Existing installation left untouched: $(INSTALLED)"; exit 1; fi
	mkdir -p "$(DESTDIR)/Applications"
	ditto "$(APP)" "$(INSTALLED)"
	codesign --verify --strict "$(INSTALLED)"

login:
	@test "$$(plutil -extract CFBundleIdentifier raw -o - "$(INSTALLED)/Contents/Info.plist")" = "$(LABEL)"
	mkdir -p "$(DESTDIR)$(HOME)/Library/LaunchAgents"
	@if [[ -e "$(LOGIN)" || -L "$(LOGIN)" ]]; then cmp -s "$(AGENT)" "$(LOGIN)" || { echo "Existing login item differs. Leaving it untouched."; exit 1; }; else install -m 644 "$(AGENT)" "$(LOGIN)"; fi

disable-login:
	@if [[ -e "$(LOGIN)" || -L "$(LOGIN)" ]]; then \
	  cmp -s "$(AGENT)" "$(LOGIN)" || { echo "Unrecognized login item. Leaving it untouched."; exit 1; }; \
	  if [[ -z "$(DESTDIR)" ]] && launchctl print "gui/$$(id -u)/$(LABEL)" >/dev/null 2>&1; then \
	    launchctl bootout "gui/$$(id -u)/$(LABEL)" || exit 1; \
	  fi; \
	  rm "$(LOGIN)"; \
	fi

uninstall:
	@if [[ -z "$(DESTDIR)" ]] && pgrep -x DevCopyKeys >/dev/null; then echo "Quit DevCopyKeys from its menu first."; exit 1; fi
	@test ! -L "$(INSTALLED)" && test "$$(plutil -extract CFBundleIdentifier raw -o - "$(INSTALLED)/Contents/Info.plist")" = "$(LABEL)"
	$(MAKE) disable-login
	@mkdir -p "$(DESTDIR)$(HOME)/Library/Application Support/DevCopyKeys/Backups"
	@backup=$$(mktemp -d "$(DESTDIR)$(HOME)/Library/Application Support/DevCopyKeys/Backups/removed-XXXXXXXX") && \
	  mv "$(INSTALLED)" "$$backup/" && echo "Removed app saved in $$backup"
