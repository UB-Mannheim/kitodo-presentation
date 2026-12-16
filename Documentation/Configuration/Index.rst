.. ==================================================
.. FOR YOUR INFORMATION
.. --------------------------------------------------
.. -*- coding: utf-8 -*- with BOM.

.. include:: ../Includes.txt


.. _system_setup:

############
System Setup
############

.. contents::
    :local:
    :depth: 2



**********
Web Server
**********

Content Security Policy
=======================

In case a Content Security Policy is set on the Kitodo.Presentation instance, make sure that ``blob:`` URLs are allowed as ``img-src``.
Otherwise, the page view may remain blank.


***********
TYPO3 Setup
***********

.. _extension-configuration:

Extension Configuration
=======================

You should check the extension configuration!

* go to the Extension Configuration (:guilabel:`Admin Tools > Settings > Extension Configuration`).
* open dlf
* check and save the configuration

The following settings are available. The file groups (``files.*``) are comma
separated lists of the values of the ``USE`` attribute of ``<mets:fileGrp>``.
Unless noted otherwise, the first existing file group is used.

.. t3-field-list-table::
 :header-rows: 1

 - :Setting:
      Setting
   :Default:
      Default
   :Description:
      Description

 - :Setting:
      annotationServerUrl
   :Default:
   :Description:
      Base URL of the annotation server that the :ref:`Annotation plugin <plugin-annotation>` uses.

 - :Setting:
      general.enableInternalProxy
   :Default:
      0
   :Description:
      Currently without effect. The proxy is switched on by ``useInternalProxy`` of the Page View plugin.

 - :Setting:
      general.userAgent
   :Default:
      Kitodo.Presentation
   :Description:
      User agent that is sent when documents are fetched.

 - :Setting:
      general.urlAllowList
   :Default:
   :Description:
      Internal hosts from which documents may be fetched, see :ref:`url-allow-list`.

 - :Setting:
      general.forceAbsoluteUrl
   :Default:
      0
   :Description:
      Create absolute links to pages and resources. This is only needed for some multi-domain environments and requires a full base URL in the site configuration.

 - :Setting:
      general.forceAbsoluteUrlHttps
   :Default:
      0
   :Description:
      Use HTTPS for absolute links. This requires a base URL with ``https://`` in the site configuration.

 - :Setting:
      general.caching
   :Default:
      0
   :Description:
      Cache parsed METS files and IIIF manifests. This improves the performance a little, but can result in a very large session table.

 - :Setting:
      general.failCacheLifetime
   :Default:
      300
   :Description:
      Number of seconds for which a document that could not be loaded is not requested again. 0 means the default.

 - :Setting:
      general.maxRemoteFileSize
   :Default:
      104857600
   :Description:
      Maximum size in bytes of files that are fetched from other servers (default: 100 MiB). 0 disables the limit.

 - :Setting:
      general.publishNewCollections
   :Default:
      1
   :Description:
      Publish new collections automatically in the OAI-PMH interface.

 - :Setting:
      general.unhideOnIndex
   :Default:
      0
   :Description:
      Currently without effect.

 - :Setting:
      general.useExternalApisForMetadata
   :Default:
      0
   :Description:
      Use external APIs (e.g. ORCID, VIAF) to get additional metadata.

 - :Setting:
      general.requiredMetadataFields
   :Default:
      document_format,record_id
   :Description:
      Metadata fields that a document must have to be indexed.

 - :Setting:
      files.useGroupsAudio
   :Default:
      AUDIO
   :Description:
      File groups for audio files.

 - :Setting:
      files.useGroupsDisplayImage
   :Default:
      DEFAULT,MAX
   :Description:
      File groups for images in the Page View, ordered by increasing size.

 - :Setting:
      files.useGroupsDownloadImage
   :Default:
      DEFAULT,MAX
   :Description:
      File groups for images for download, ordered by increasing size.

 - :Setting:
      files.useGroupsImage
   :Default:
      DEFAULT,MAX
   :Description:
      File groups for page images, ordered by increasing size. Deprecated, use ``useGroupsDisplayImage`` and ``useGroupsDownloadImage``.

 - :Setting:
      files.useGroupsThumbnail
   :Default:
      THUMBS
   :Description:
      File groups for thumbnails.

 - :Setting:
      files.useGroupsDownload
   :Default:
      DOWNLOAD
   :Description:
      File groups for files for download. Deprecated, use ``useGroupsDownloadFile``.

 - :Setting:
      files.useGroupsDownloadFile
   :Default:
      DOWNLOAD
   :Description:
      File groups for files for download.

 - :Setting:
      files.useGroupsFulltext
   :Default:
      FULLTEXT
   :Description:
      File groups for full texts.

 - :Setting:
      files.useGroupsScore
   :Default:
      SCORE
   :Description:
      File groups for music scores (MEI).

 - :Setting:
      files.useGroupsModel
   :Default:
      DEFAULT
   :Description:
      File groups for 3D models.

 - :Setting:
      files.useGroupsVideo
   :Default:
      VIDEO,DEFAULT
   :Description:
      File groups for video files.

 - :Setting:
      files.useGroupsWaveform
   :Default:
      WAVEFORM
   :Description:
      File groups for audio waveform data.

 - :Setting:
      iiif.indexAnnotations
   :Default:
      0
   :Description:
      Treat IIIF annotations with the motivation "painting" as full text.

 - :Setting:
      iiif.thumbnailWidth
   :Default:
      150
   :Description:
      Maximum width of thumbnails for IIIF images without a thumbnail declaration.

 - :Setting:
      iiif.thumbnailHeight
   :Default:
      150
   :Description:
      Maximum height of thumbnails for IIIF images without a thumbnail declaration.

 - :Setting:
      solr.https
   :Default:
      0
   :Description:
      Use HTTPS for the connection to Solr.

 - :Setting:
      solr.host
   :Default:
      localhost
   :Description:
      Host name of the Solr server.

 - :Setting:
      solr.port
   :Default:
      8983
   :Description:
      Port of the Solr server.

 - :Setting:
      solr.path
   :Default:
      /
   :Description:
      Path of the Solr server, without ``/solr``.

 - :Setting:
      solr.user
   :Default:
   :Description:
      User name for basic authentication.

 - :Setting:
      solr.pass
   :Default:
   :Description:
      Password for basic authentication.

 - :Setting:
      solr.timeout
   :Default:
      10
   :Description:
      Timeout in seconds.

 - :Setting:
      solr.allowCoreDelete
   :Default:
      0
   :Description:
      Also delete the core in Apache Solr when its record is deleted in the backend.

 - :Setting:
      embedded3dviewer.viewerModelFormatMapping
   :Default:
   :Description:
      Viewers and their model formats, see :ref:`Embedded 3D Viewer Configuration`. Example: ``dlf-model-viewer:glb;dlf-threejs:ply,obj``

 - :Setting:
      embedded3dviewer.defaultViewer
   :Default:
   :Description:
      Viewer for all formats without mapping. If empty, the built-in ``model-viewer`` is used.

The names of the Solr index fields can be changed with the settings
``solr.fields.*``. They must match the names in :file:`schema.xml`.

.. _url-allow-list:

Allowed hosts for server-side requests
--------------------------------------

To prevent server-side request forgery (SSRF), the server only fetches documents
and document resources from hosts that are either publicly routable or listed in
the extension configuration.

The setting :code:`general.urlAllowList` is a comma-separated list of host names
that the server may fetch even if they do not resolve to a public address.
Wildcards such as :code:`*.example.org` are supported.

.. code-block:: text

   kitodo-production.example.org, *.iiif.example.org

If a document is loaded from an internal host, or if a document references
resources on an internal host (for example an IIIF image server or an
annotation server), that host must be listed here. Otherwise the request is
refused and a warning is written to the TYPO3 log.

Note that hosts which resolve to private, loopback, link-local or otherwise
reserved addresses are rejected by default. This includes the cloud metadata
address :code:`169.254.169.254`. Redirects are validated in the same way, so a
document cannot be used to reach an internal service through a redirect either.

Tenant Configuration
====================

You must create a data folder for some Kitodo.Presentation configuration records like metadata,
structures, solrCore and formats (namespaces). This can be achieved easily with the 'New Tenant'
backend module on the left side in section 'Admin Tools'.

Make sure, all fields are green. Then all necessary records are created.

TYPO3 Configuration
===================

Disable caching in certain situations
-------------------------------------

Navigation Plugin
~~~~~~~~~~~~~~~~~

The *navigation plugin* provides a page selection dropdown input field. The
resulting action url cannot contain a valid cHash value.

The default behaviour of TYPO3 is to call the pageNotFound handler and/or
to show an exception:

.. figure:: ../Images/Configuration/typo3_pagenotfoundonchasherror.png
   :width: 820px
   :alt: TYPO3 Error-Message "Reason: Request parameters could not be validated (&cHash empty)"

   TYPO3 Error-Message "Reason: Request parameters could not be validated (&cHash empty)"

This is not the desired behaviour. You should disable this check by setting
:code:`$GLOBALS['TYPO3_CONF_VARS']['FE']['pageNotFoundOnCHashError'] = false` to
show the requested page instead. The caching will be disabled in this case.

.. figure:: ../Images/Configuration/New_TYPO3_site.png
   :width: 820px
   :alt: TYPO3 Configuration of pageNotFoundOnCHashError in Install Tool

   TYPO3 Configuration of pageNotFoundOnCHashError in Settings Module

This configuration is written to :file:`config/system/settings.php`:

.. code-block:: php

    'FE' => [
        'pageNotFoundOnCHashError' => false,
    ],


Avoid empty Workview
~~~~~~~~~~~~~~~~~~~~

You may notice from time to time that the viewer page stays empty even though you
pass the :code:`tx_dlf[id]` parameter.

This happens, if someone called the viewer page without any parameters or with parameters
without a valid cHash. In this case, TYPO3 saves the page to its cache. If you call the
viewer page again with any parameter and without a cHash, the cached page is
delivered.

With the search plugin or the searchInDocument tool this may disable the search functionality.

To avoid this, you must configure :code:`tx_dlf[id]` to require a cHash. As the
viewer is usually called without a valid cHash, TYPO3 then renders the page
uncached, provided that :code:`pageNotFoundOnCHashError` is disabled as
described above.

Add this setting to your :file:`config/system/settings.php`. Note that it is a
list of parameter names:

.. code-block:: php

    'FE' => [
        'cacheHash' => [
            'requireCacheHashPresenceParameters' => [
                'tx_dlf[id]',
            ],
        ],
    ],

This setting is not needed if :code:`enforceValidation` is enabled in the same
section, which is the default for new TYPO3 installations. Then all parameters
require a cHash.

Tip: Use the backend module :guilabel:`Admin Tools > Settings > Configure Installation-Wide Options`.


TypoScript Basic Configuration
------------------------------

Please include the Template "Basic Configuration (dlf)". This template adds the
stylesheets and JavaScript files of the plugins (including jQuery and
OpenLayers) to your page and sets the defaults of several plugins.

Then set these two TypoScript constants. They apply to all plugins in the page
tree:

.. code-block:: typoscript

   # ID of the data folder with the Kitodo.Presentation records
   plugin.tx_dlf.persistence.storagePid = 123
   # UID of the Solr core that is used if a plugin does not set its own
   plugin.tx_dlf.persistence.solrCoreUid = 1


Slug Configuration
------------------

With the advanced routing feature of TYPO3 it is possible to create speaking
URLs ("slugs") for extensions, too.

TYPO3 documentation about `Advanced Routing Configuration <https://docs.typo3.org/m/typo3/reference-coreapi/13.4/en-us/ApiOverview/Routing/AdvancedRoutingConfiguration.html>`_.

The following code is an example of a route enhancer for the workview page on uid=14.

.. code-block:: yaml
   :linenos:

   routeEnhancers:
     KitodoWorkview:
       type: Plugin
       namespace: tx_dlf
       limitToPages:
         - 14
       routePath: '/{id}/{page}'
       requirements:
         id: '(\d+)|(http.*xml)'
         page: \d+
     KitodoWorkviewDouble:
       type: Plugin
       namespace: tx_dlf
       limitToPages:
         - 14
       routePath: '/{id}/{page}/{double}'
       requirements:
         id: '(\d+)|(http.*xml)'
         page: \d+
         double: '[0-1]'


.. _configuration-solr:

*****************
Solr Installation
*****************

This extension doesn't include Solr, but just a prepared configuration set.
To setup Apache Solr, perform the following steps:

1. Make sure you have Apache Solr 8.11 or 9.x installed and running.

   Download Solr from https://solr.apache.org/downloads.html.
   Other versions may work but are not tested.

2. Copy the config set to your Solr home directory.

   .. code-block:: bash

      cp -r vendor/kitodo/presentation/Configuration/ApacheSolr/configsets/dlf $SOLR_HOME/configsets/

   With Solr 8, use the configuration file for this version:

   .. code-block:: bash

      mv $SOLR_HOME/configsets/dlf/conf/solrconfig_8.11.2.xml $SOLR_HOME/configsets/dlf/conf/solrconfig.xml

3. Get the Solr OCR Highlighting plugin and put it into the installation directory of Solr (``$SOLR_INSTALL``, e.g. :file:`/opt/solr`).

   The plugin is available on GitHub: https://github.com/dbmdz/solr-ocrhighlighting/releases.
   The documentation can be found here: https://dbmdz.github.io/solr-ocrhighlighting/.

   The Solr OCR Highlighting plugin is required for full text search as of Kitodo.Presentation 3.3.
   Version 0.9.1 is the minimum version. Choose the build for your Solr major version (8 or 9).

   .. code-block:: bash

      # Solr 9
      mkdir -p $SOLR_INSTALL/modules/ocrsearch/lib
      cp solr-ocrhighlighting-0.9.1.jar $SOLR_INSTALL/modules/ocrsearch/lib/

   For Solr 8, use :file:`contrib/ocrsearch/lib` instead of :file:`modules/ocrsearch/lib`.

4. Restart Solr.

5. Enter the connection data of Solr in the :ref:`extension configuration <extension-configuration>`.

6. Using basic authentication is optional but recommended.

   The documentation is available here:
   https://solr.apache.org/guide/solr/latest/deployment-guide/basic-authentication-plugin.html
