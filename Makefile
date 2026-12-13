ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:14.0
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = UIScale
UIScale_FILES = Tweak.xm
UIScale_CFLAGS = -fobjc-arc
UIScale_FRAMEWORKS = UIKit Foundation
UIScale_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk
