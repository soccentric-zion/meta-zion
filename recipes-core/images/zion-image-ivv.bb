require recipes-core/images/zion-image-production.bb

SUMMARY = "Zion OS IV&V image"
DESCRIPTION = "The production image plus Zion-Client, the HAL test programs, developer login and debug tools, for verification and validation."

ZION_VALIDATION_PACKAGES = "zion-client zion-hal-tests"
# Login zion/zion with sudo, SSH with a password, debug and test tools.
ZION_DEVELOPER_IMAGE = "1"
# The Python SDK talks to Zion-Client directly.
ZION_SDK_ACCESS = "1"
