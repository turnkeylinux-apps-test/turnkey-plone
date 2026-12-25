Plone - Open Source Content Management
======================================

`Plone`_ is a free and open source content management system written in Python,
for web sites, intranets and document publishing. It is known for its security,
its workflows and its detailed permissions.

This is an unofficial **test build**. Do not use it in production.

This appliance includes all the standard features in `TurnKey Core`_, and on
top of that:

- Plone configurations:

   - Version 6.2.4 with the classic interface (Classic UI), installed with pip in
     /opt/plone. The new interface, Volto, is not included: it needs Node.js and
     more memory.

     **Security note**: Updates to Plone may require supervision so they **ARE
     NOT** configured to install automatically. See the `Plone documentation`_
     for upgrading.

   - The site is ready to use. Change title and language in *Site Setup*.
   - Configuration in /etc/plone, database and files in /var/lib/plone.
   - Old versions of the objects are removed from the database every week. Plone
     stops for a moment meanwhile.
   - Log: ``journalctl -u plone``

- SSL support out of the box.
- Postfix MTA (bound to localhost) to allow sending of email (e.g., password
  recovery).
- Webmin modules for configuring Apache2 and Postfix.

2 GB of RAM are recommended.

Zope administration
-------------------

The root of Zope, needed for example to create other sites, is not reachable from
the network. Open a tunnel and visit http://localhost:8080/ ::

    ssh -L 8080:127.0.0.1:8080 root@APPLIANCE

Credentials *(passwords set at first boot)*
-------------------------------------------

-  Webmin, SSH: username **root**
-  Plone: username **admin**


.. _Plone: https://plone.org/
.. _TurnKey Core: https://www.turnkeylinux.org/core
.. _Plone documentation: https://6.docs.plone.org/
