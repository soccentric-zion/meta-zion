require recipes-core/images/zion-image-production.bb

SUMMARY = "Zion OS IV&V image"
DESCRIPTION = "The production image plus Zion-Client, developer login and debug tools, for verification and validation."

ZION_VALIDATION_PACKAGES = "zion-client"
# Login zion/zion with sudo, SSH with a password, debug and test tools.
ZION_DEVELOPER_IMAGE = "1"
