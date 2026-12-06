# LexDaily build commands (see README). Never targets the `booted` device.
DEVICE  ?= LexDaily
DEVTYPE ?= iPhone 17 Pro
RUNTIME ?= com.apple.CoreSimulator.SimRuntime.iOS-26-5
APP     := .build/DerivedData/Build/Products/Debug-iphonesimulator/LexDaily.app
ARGS    ?=
FILTER  ?=

.PHONY: gen open build test sim run shot

gen:
	@xcodegen generate --quiet

open: gen
	open LexDaily.xcodeproj

build: gen
	xcodebuild -project LexDaily.xcodeproj -scheme LexDaily -configuration Debug \
	  -destination 'generic/platform=iOS Simulator' -derivedDataPath .build/DerivedData \
	  -quiet build
	@echo "Built: $(APP)"

test:
	cd Packages/LexCore && swift test $(if $(FILTER),--filter $(FILTER),)

sim:
	@xcrun simctl list devices | grep -q "    $(DEVICE) (" || xcrun simctl create "$(DEVICE)" "$(DEVTYPE)" $(RUNTIME)

run: sim build
	-@xcrun simctl boot "$(DEVICE)" 2>/dev/null
	xcrun simctl install "$(DEVICE)" "$(APP)"
	xcrun simctl launch --terminate-running-process "$(DEVICE)" $$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$(APP)/Info.plist") $(ARGS)

shot:
	@mkdir -p .build/shots; f=.build/shots/$$(date +%Y%m%d-%H%M%S).png; \
	  xcrun simctl io "$(DEVICE)" screenshot "$$f" >/dev/null && echo "$$f"
