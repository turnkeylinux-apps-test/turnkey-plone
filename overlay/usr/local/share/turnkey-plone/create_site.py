# create the Plone site (at build time)
import transaction
from AccessControl.SecurityManagement import newSecurityManager
from Products.CMFPlone.factory import addPloneSite

app = app  # noqa: F821, PLW0127 (given by zconsole)
newSecurityManager(None, app.acl_users.getUser("admin").__of__(app.acl_users))
assert "Plone" not in app.objectIds()
addPloneSite(
    app, "Plone", title="Plone", description="", distribution_name="classic",
    setup_content=True, default_language="en", portal_timezone="UTC")
transaction.commit()
assert "Plone" in app.objectIds()
print("site created")
