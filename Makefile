APP_NAME      := MicDucker
BUNDLE_ID     := io.github.andronedev.micducker
INSTALL_DIR   ?= $(HOME)/Applications
# Ad-hoc by default. Set it to a Developer ID to keep the Accessibility
# permission across rebuilds: make install SIGN_IDENTITY="Developer ID Application: ..."
SIGN_IDENTITY ?= -

BUILD_DIR := build
APP       := $(BUILD_DIR)/$(APP_NAME).app
AGENT     := $(HOME)/Library/LaunchAgents/$(BUNDLE_ID).plist
DOMAIN    := gui/$(shell id -u)
SOURCES   := $(wildcard Sources/*.swift)

.PHONY: build install uninstall restart logs clean

build: $(APP)

$(APP): $(SOURCES) Resources/Info.plist
	@mkdir -p $(APP)/Contents/MacOS
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	swiftc -O $(SOURCES) -o $(APP)/Contents/MacOS/$(APP_NAME)
	codesign --force --sign "$(SIGN_IDENTITY)" --identifier $(BUNDLE_ID) $(APP)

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

clean:
	rm -rf $(BUILD_DIR)
