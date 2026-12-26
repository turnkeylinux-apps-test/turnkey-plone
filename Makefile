COMMON_CONF += apache-credit

CREDIT_ANCHORTEXT = Plone Appliance
# not on the editing pages
CREDIT_LOCATION = ~ "^/(?!(.*manage|.*edit|.*@@))"

include $(FAB_PATH)/common/mk/turnkey/apache.mk
include $(FAB_PATH)/common/mk/turnkey.mk
