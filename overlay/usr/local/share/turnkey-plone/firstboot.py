# set password and email of the administrator, new secrets
import os

import transaction
from plone import api
from plone.keyring.interfaces import IKeyManager
from zope.component import getUtility
from zope.component.hooks import setSite

app = app  # noqa: F821, PLW0127 (given by zconsole)

password = os.environ.get("PLONE_PASS")
if password:
    users = app.acl_users.users
    users.updateUserPassword("admin", password)

for site in app.objectValues("Plone Site"):
    setSite(site)
    email = os.environ.get("PLONE_EMAIL")
    if email:
        api.portal.set_registry_record("plone.email_from_address", email)
        api.portal.set_registry_record("plone.email_from_name", site.title or "Plone")
    # keys of the login cookies and of the forms
    if os.environ.get("PLONE_SECRETS"):
        manager = getUtility(IKeyManager)
        for ring in manager.values():
            ring.clear()
            ring.fill()
    setSite(None)

transaction.commit()
print("done")
