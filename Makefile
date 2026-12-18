APP_NAME      := MicDucker
BUNDLE_ID     := io.github.andronedev.micducker
INSTALL_DIR   ?= $(HOME)/Applications
# Ad-hoc by default. Set it to a Developer ID to keep the Accessibility
# permission across rebuilds: make install SIGN_IDENTITY="Developer ID Application: ..."
SIGN_IDENTITY ?= -
# Optional, for `make release`: a profile saved with `xcrun notarytool store-credentials`.
NOTARY_PROFILE ?=

BUILD_DIR := build
APP       := $(BUILD_DIR)/$(APP_NAME).app
AGENT     := $(HOME)/Library/LaunchAgents/$(BUNDLE_ID).plist
DOMAIN    := gui/$(shell id -u)
SOURCES   := $(wildcard Sources/*.swift)
VERSION   := $(shell /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
ZIP       := $(BUILD_DIR)/$(APP_NAME).zip
SIGN_FLAGS := $(if $(filter -,$(SIGN_IDENTITY)),,--options runtime --timestamp)

.PHONY: build install uninstall restart logs release clean

build: $(APP)

$(APP): $(SOURCES) Resources/Info.plist
	@mkdir -p $(APP)/Contents/MacOS
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	swiftc -O $(SOURCES) -o $(APP)/Contents/MacOS/$(APP_NAME)
	codesign --force --sign "$(SIGN_IDENTITY)" $(SIGN_FLAGS) --identifier $(BUNDLE_ID) $(APP)

install: build
	-launchctl bootout $(DOMAIN)/$(BUNDLE_ID) 2>/dev/null
	@mkdir -p $(INSTALL_DIR) $(dir $(AGENT))
	rm -rf $(INSTALL_DIR)/$(APP_NAME).app
	cp -R $(APP) $(INSTALL_DIR)/
	sed 's|@EXECUTABLE@|$(INSTALL_DIR)/$(APP_NAME).app/Contents/MacOS/$(APP_NAME)|' Resources/launchd.plist > $(AGENT)
	launchctl bootstrap $(DOMAIN) $(AGENT)
	@echo "Installed. Allow $(APP_NAME) in System Settings > Privacy & Security > Accessibility."

uninstall:
	-launchctl bootout $(DOMAIN)/$(BUNDLE_ID) 2>/dev/null
	rm -f $(AGENT)
	rm -rf $(INSTALL_DIR)/$(APP_NAME).app
	-tccutil reset Accessibility $(BUNDLE_ID)

restart:
	launchctl kickstart -k $(DOMAIN)/$(BUNDLE_ID)

logs:
	tail -f $(HOME)/Library/Logs/$(APP_NAME).log

# A universal (Apple silicon + Intel) app, zipped for GitHub Releases.
release: clean
	@mkdir -p $(APP)/Contents/MacOS
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	swiftc -O -target arm64-apple-macos14.2 $(SOURCES) -o $(BUILD_DIR)/arm64
	swiftc -O -target x86_64-apple-macos14.2 $(SOURCES) -o $(BUILD_DIR)/x86_64
	lipo -create $(BUILD_DIR)/arm64 $(BUILD_DIR)/x86_64 -output $(APP)/Contents/MacOS/$(APP_NAME)
	codesign --force --sign "$(SIGN_IDENTITY)" $(SIGN_FLAGS) --identifier $(BUNDLE_ID) $(APP)
	ditto -c -k --keepParent $(APP) $(ZIP)
ifneq ($(NOTARY_PROFILE),)
	xcrun notarytool submit $(ZIP) --keychain-profile "$(NOTARY_PROFILE)" --wait
	xcrun stapler staple $(APP)
	rm $(ZIP) && ditto -c -k --keepParent $(APP) $(ZIP)
endif
	@echo "Built $(ZIP)"

clean:
	rm -rf $(BUILD_DIR)
