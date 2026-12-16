.. ==================================================
.. FOR YOUR INFORMATION
.. --------------------------------------------------
.. -*- coding: utf-8 -*- with BOM.

.. include:: ../Includes.txt


.. _configuration:

################
Plugin Reference
################

.. contents::
    :local:
    :depth: 4

Kitodo Plugin Reference
=======================

Common Settings
---------------

.. _fluidplugins:

Fluid Template Configuration
^^^^^^^^^^^^^^^^^^^^^^^^^^^^

As of Kitodo.Presentation 4.0 the Fluid rendering engine is used. The former
marker templates for plugins are not supported anymore.

Now, all HTML markup is done in Fluid. To use different templates, you have
to overload the templates by the common TYPO3 way.

The following TypoScript defines additional paths inside an "example" extension::

   plugin.tx_dlf {
      view {
         templateRootPaths {
            10 = EXT:example/Resources/Private/Plugins/Kitodo/Templates
         }
         partialRootPaths {
            10 = EXT:example/Resources/Private/Plugins/Kitodo/Partials
         }
      }
   }

In this example, you place the customized fluid template into this file::

   EXT:example/Resources/Private/Plugins/Kitodo/Templates/Navigation/Main.html


.. _plugin-annotation:

Annotation
----------

The Annotation plugin lists, for the current page, the annotations that an
external annotation server has stored for the document. The annotations are
only requested for METS documents that contain a MODS identifier of the type
``purl``.

The plugin has no settings of its own. The base URL of the annotation server is
set for the whole installation by the value :code:`annotationServerUrl` in the
:ref:`extension configuration <extension-configuration>`. If it is empty, no
annotations are requested.

.. note::

   The setting :typoscript:`plugin.tx_dlf_annotation.settings.apiUrl`, which is
   part of the TypoScript template, is not evaluated.


Basket
------

:typoscript:`plugin.tx_dlf_basket.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      pregeneration
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Request the generation of the PDF files in advance, before the user downloads them.

 - :Property:
      pdfgenerate
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      URL of the service that generates the PDF files, without parameters.

 - :Property:
      pdfdownload
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      URL of the service that delivers the PDF files, without parameters.

 - :Property:
      pdfprint
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      URL of the service that prints the PDF files, without parameters.

 - :Property:
      pdfparams
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      ##docId##,##startpage##,##endpage##,##startx##,##starty##,##endx##,##endy##,##rotation##
   :Description:
      Parameters that are appended to the URLs above. The placeholders are replaced by the values of the basket entry.

 - :Property:
      pdfparamseparator
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      `*`
   :Description:
      Separator between the parameters of several documents.

 - :Property:
      basketGoToButton
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show a button that leads to the basket page.

 - :Property:
      targetBasket
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Basket* plugin.

Calendar
--------

The calendar plugin may be used with newspaper and ephemeras (periodical
published media). The plugin shows itself an overview of all available
years or all issues in a calendar view of a selected year.

You can't place the plugin together with the pageview plugin on one page.
But you can use TypoScript conditions on this page to select the proper
plugin e.g by setting some specific FLUID variables.

This is an example usage of the TypoScript condition ("getDocumentType")::

    [getDocumentType({$plugin.tx_dlf.persistence.storagePid}) === 'ephemera' or getDocumentType({$plugin.tx_dlf.persistence.storagePid}) === 'newspaper']
    page.10.variables {
        isNewspaper = TEXT
        isNewspaper.value = newspaper_anchor
    }
    [END]

    [getDocumentType({$plugin.tx_dlf.persistence.storagePid}) === 'year']
    page.10.variables {
        isNewspaper = TEXT
        isNewspaper.value = newspaper_year
    }
    [END]

    [getDocumentType({$plugin.tx_dlf.persistence.storagePid}) === 'issue']
    page.10.variables {
        isNewspaper = TEXT
        isNewspaper.value = newspaper_issue
    }
    [END]

The `{$plugin.tx_dlf.persistence.storagePid}` is a TypoScript constant holding the Kitodo.Presentation storage pid.

This way, the FLUID variable "isNewspaper" is set according to the given
value. Inside the FLUID template it's possible to switch to the right plugin
now.

:typoscript:`plugin.tx_dlf_calendar.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      initialDocument
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the document that is shown if no document was requested, e.g. a newspaper or ephemera.

 - :Property:
      showEmptyYears
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show years without issues.

 - :Property:
      showEmptyMonths
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show months without issues.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

Collection
----------

The collection plugin shows one collection, all collections or selected collections. It can be used to display the list
of collections or the contents of a single collection. The plugin is configured in the TypoScript and in the FlexForm.

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_collection.settings.list.paginate`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      itemsPerPage
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      25
   :Description:
      Number of entries per page.

 - :Property:
      insertAbove
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1
   :Description:
      Show the page navigation above the list.

 - :Property:
      insertBelow
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1
   :Description:
      Show the page navigation below the list.

 - :Property:
      maximumNumberOfLinks
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      10
   :Description:
      Maximum number of page links in the page navigation.

 - :Property:
      section
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      showResults
   :Description:
      ID of the HTML element to which the links of the page navigation jump.

FlexForm Configuration
^^^^^^^^^^^^^^^^^^^^^^

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      collections
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      UIDs of the collections to show. If empty, all collections are shown.

 - :Property:
      solrcore
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the Solr core.

 - :Property:
      showUserDefined
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Also show collections that were defined by frontend users.

 - :Property:
      showSingle
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show the first collection selected in ``collections`` directly, instead of a list of collections.

 - :Property:
      showOverview
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show the overview (description) in the view of a single collection.

 - :Property:
      showDocuments
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show the documents in the view of a single collection.

 - :Property:
      randomize
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show the collections in random order.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *List View* plugin.

 - :Property:
      targetFeed
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Feeds* plugin.

 - :Property:
      targetPidPageView
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

Embedded 3D Viewer
------------------

The embedded3dviewer plugin renders an iFrame in which the configured 3D viewer displays the model.

:typoscript:`plugin.tx_dlf_embedded3dviewer.settings.`

FlexForm Configuration
^^^^^^^^^^^^^^^^^^^^^^

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Description:
      Description

 - :Property:
      document
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Description:
      The URL of the XML document which contains the model.

 - :Property:
      model
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Description:
      The URL of the 3D model.

 - :Property:
      viewer
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Description:
      Override the default viewer from the extension configuration (see :ref:`Embedded 3D Viewer Configuration`) with a supported viewer (from the "dlf_3d_viewers" directory).

 - :Property:
      queryString
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Description:
      Query string that is appended to the URL of the embedded viewer.

Feeds
-----

The feeds plugin renders a RSS 2.0 feed of last updated documents of all or a specific collection.

The following steps are necessary to activate the plugin:

a. Create a new page "Feed" with slug "feed".
b. Create an extension template on this page and include the TypoScript template of the feeds plugin.
c. Place the "Kitodo Feeds" plugin on it and configure it for your needs.

The TypoScript part is necessary to switch the page rendering to a different page object.

:typoscript:`plugin.tx_dlf_feeds.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      collections
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      UIDs of the collections that may be requested if ``excludeOtherCollections`` is set.

 - :Property:
      excludeOtherCollections
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Return an empty feed if a collection is requested (``tx_dlf_feeds[collection]``) that is not listed in ``collections``.

      The FlexForm option "Show only documents from the selected collection(s)" is stored under a different name (``excludeOther``) and has no effect. Set this property in TypoScript.

 - :Property:
      library
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the library that is named as copyright holder of the feed.

 - :Property:
      limit
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      50
   :Description:
      Maximum number of documents in the feed.

 - :Property:
      prependSuperiorTitle
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Put the title of the superior work in front of the title. This is always done for documents without a title.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

 - :Property:
      title
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      Title of the feed.

 - :Property:
      description
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      Description of the feed.

List View
---------

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_listview.settings.list.paginate`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
       Property
   :Data Type:
       Data type
   :Default:
       Default
   :Description:
      Description

 - :Property:
      itemsPerPage
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      25
   :Description:
      Number of entries per page.

 - :Property:
      insertAbove
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1
   :Description:
      Show the page navigation above the list.

 - :Property:
      insertBelow
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1
   :Description:
      Show the page navigation below the list.

 - :Property:
      maximumNumberOfLinks
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      10
   :Description:
      Maximum number of page links in the page navigation.

 - :Property:
      section
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      showResults
   :Description:
      ID of the HTML element to which the links of the page navigation jump.

FlexForm Configuration
^^^^^^^^^^^^^^^^^^^^^^

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      limit
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      25
   :Description:
      Not evaluated. Use ``list.paginate.itemsPerPage`` (see above) to set the number of documents per page.

 - :Property:
      targetPidPageView
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

 - :Property:
      getTitle
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show the title of the parent document if a document has no title itself.

 - :Property:
      getStructurePath
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show where in the structure of the document the search result is located (similar to a breadcrumb).

 - :Property:
      basketButton
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show a button that adds the document to the basket.

 - :Property:
      targetBasket
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Basket* plugin.

 - :Property:
      solrcore
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the Solr core.

Media Player
------------

The MediaPlayer plugin is only active if the selected document has valid audio or video file use groups (useGroupsAudio, useGroupsVideo).

:typoscript:`plugin.tx_dlf_mediaplayer.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      excludeOther
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show only documents from the selected page.

 - :Property:
      elementId
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      tx-dlf-media
   :Description:
      ID value of the HTML element for the media player.

 - :Property:
      shareButtons
   :Data Type:
      array
   :Default:
   :Description:
      Share buttons of the bookmark dialog.

 - :Property:
      equalizer.enabled
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show the equalizer. See :ref:`eq_configuration` for the presets.

 - :Property:
      constants.prevChapterTolerance
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      5
   :Description:
      Number of seconds after the start of a chapter in which "previous chapter" jumps to the previous chapter instead of the start of the current one.

The player has more options, which are only available in TypoScript. They are
explained in the :ref:`commented example <mediaplayer_configuration>`.

Metadata
--------

:typoscript:`plugin.tx_dlf_metadata.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      excludeOther
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show only documents from the selected page.

 - :Property:
      linkTitle
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Link the title to the page given by ``targetPid``.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:

   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

 - :Property:
      getTitle
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show the title of the parent document if the document has no title itself.

 - :Property:
      showFull
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show all available metadata. Otherwise only the metadata that is marked for list views is shown.

 - :Property:
      rootline
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      0
   :Description:
      Structure levels whose metadata is shown:

      * 0: only the structure element to which the current page belongs
      * 1: all structure elements from the top level down to the current page
      * 2: only the metadata of the whole document (title data)

 - :Property:
      separator
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      `#`
   :Description:
      Separator for metadata with several values. The default is only set by the FlexForm. Set the value if the plugin is used in TypoScript only, because multi-valued metadata leads to an error without it.

 - :Property:
      originalIiifMetadata
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show the metadata of IIIF manifests exactly as given in the manifest.

.. note::

   The FlexForm also offers ``iiifMetadataWrap``, ``displayIiifDescription``,
   ``displayIiifRights`` and ``displayIiifLinks``. These options are currently
   not evaluated when the metadata is rendered.

.. _multiview:

Multi View
----------

The Multi View plugin opens a grid in which several documents can be shown
side by side, each embedded in its own frame. The documents and their pages
are selected through the request parameters :code:`tx_dlf[multiview]` and
:code:`tx_dlf[multiViewSource][<n>]`. A URL is normally not assembled by hand:
the ``multiViewAddSourceTool`` of the :ref:`Toolbox <plugin-toolbox>` offers an
input field for the URL of another document and adds that document to the grid. The grid layout (position and size of
each frame) is created with `Gridstack <https://gridstackjs.com/>`__ and is
remembered in a cookie, so it is preserved for the current user.

.. note::

    When :code:`tx_dlf[multiview]` is set, the gridstack and Multi View
    JavaScript are loaded and the Page View plugin is expected to be embedded
    in a frame rather than rendered directly on the page. The demo site
    (see :ref:`demo-site`) combines the two plugins this way.

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_multiview.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      multiDocumentTypes
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Description:
      Comma separated list of structure types for which the current document
      is expanded into its child documents and added to the grid in one step.
      Leave empty to compare independent documents side by side.

Navigation
----------

This plugin adds a navigation to the page view for navigating through the pages of a document. The navigation buttons are displayed in the order included in configuration.
Features `pagesBackward` and `pagesForward` offer adding multiple navigation buttons grouped together.

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_navigation.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Values:
      Values
   :Description:
      Description

 - :Property:
      features
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      By default all features are activated. The selection is stored as comma separated list.

      doublePage,pageFirst,pageBack,pageStepBack,pageSelect,pageForward,pageStepForward,pageLast,listView,measureForward,measureBack,documentBack,documentForward
   :Values:
      * documentBack
      * documentForward
      * doublePage
      * listView
      * measureBack
      * measureForward
      * pageBack
      * pageFirst
      * pageForward
      * pageLast
      * pageSelect
      * pageStepBack
      * pageStepForward
      * pagesBackward
      * pagesForward
   :Description:
      Navigation elements in the order in which they are shown. ``pagesBackward`` and ``pagesForward`` are only available in TypoScript.

 - :Property:
      pageStep
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      5
   :Description:
      Number of pages that ``pageStepBack`` and ``pageStepForward`` skip.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *List View* plugin, to which the ``listView`` link leads back.

OAI-PMH
-------

The plugin provides an OAI-PMH 2.0 interface. Place it on a page of its own and include the TypoScript template "OAI-PMH Plugin Configuration" there, which switches the page rendering to XML output.

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_oaipmh.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      library
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the library that provides the data (repository name, contact etc.).

 - :Property:
      solrcore
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the Solr core.

 - :Property:
      limit
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      5
   :Description:
      Number of records per response.

 - :Property:
      solrLimit
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      50000
   :Description:
      Maximum number of results that are requested from Solr.

 - :Property:
      expired
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1800
   :Description:
      Lifetime of resumption tokens in seconds.

 - :Property:
      showUserDefined
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Also provide collections that were defined by frontend users as sets.

 - :Property:
      stylesheet
   :Data Type:
      :ref:`t3tsref:data-type-resource`
   :Default:
   :Description:
      XSL stylesheet that browsers use to display the XML output.

Page Grid
---------

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_pagegrid.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      paginate.itemsPerPage
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      10
   :Description:
      Number of thumbnails per page. The default applies to TypoScript. For plugins that are added in the backend, the FlexForm sets 24.

 - :Property:
      placeholder
   :Data Type:
      :ref:`t3tsref:data-type-resource`
   :Default:
      (no default)
   :Description:
      Image shown instead of a thumbnail for pages that have no thumbnail.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

Page View
---------

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_pageview.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      excludeOther
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show only documents from the selected page.

 - :Property:
      features
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
      (none)
   :Description:
      OpenLayers controls to create, comma separated. Valid values: ``OverviewMap``, ``ZoomPanel``.

 - :Property:
      elementId
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      tx-dlf-map
   :Description:
      ID value of the HTML element for the document images.

 - :Property:
      progressElementId
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      tx-dlf-page-progress
   :Description:
      ID value of the HTML element for the page progress bar.

 - :Property:
      useInternalProxy
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Serve the page images through the extension's own proxy instead of
      linking to the original image URLs.

 - :Property:
      basketButton
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show an "add to basket" button for the current page.

 - :Property:
      basket.crop
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Enable the cropping tool, which lets the user select a region of the
      page to add to the basket. Only available when ``basketButton`` is set.

 - :Property:
      basket.magnifier
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Enable the magnifier, which shows a zoomed view of the page at the
      mouse location. Only available when ``basketButton`` is set.

 - :Property:
      targetBasket
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:

   :Description:
      ID of the page with the *Basket* plugin.

 - :Property:
      multiViewType
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Description:
      Optional type for the Multi-View feature, see :ref:`Multi View <multiview>`.

 - :Property:
      fullscreenElementId
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      (value of ``elementId``)
   :Description:
      ID value of the HTML element that is shown in fullscreen mode. This setting exists only on the demo branch, see :ref:`demo-kiosk-fullscreen`.

Search
------

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_search.settings.list.paginate`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      itemsPerPage
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      25
   :Description:
      Number of entries per page.

 - :Property:
      insertAbove
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1
   :Description:
      Show the page navigation above the list.

 - :Property:
      insertBelow
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      1
   :Description:
      Show the page navigation below the list.

 - :Property:
      maximumNumberOfLinks
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      10
   :Description:
      Maximum number of page links in the page navigation.

 - :Property:
      section
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      showResults
   :Description:
      ID of the HTML element to which the links of the page navigation jump.

FlexForm Configuration
^^^^^^^^^^^^^^^^^^^^^^

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      fulltext
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
   :Description:
      Let the user choose between a search in the metadata and in the full texts.

 - :Property:
      fulltextPreselect
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Preselect the full text search.

 - :Property:
      datesearch
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show input fields to restrict the search to a period.

 - :Property:
      solrcore
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
   :Description:
      UID of the Solr core.

 - :Property:
      extendedSlotCount
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      0
   :Description:
      Number of input rows of the extended search. With 0, the extended search is not shown.

 - :Property:
      extendedFields
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      Index names of the metadata fields that are offered in the extended search.

 - :Property:
      searchIn
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      Offer to restrict the search to the current document (``document``), the current collection (``collection``) or both (``all``). With ``none``, no such choice is offered.

 - :Property:
      collections
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      UIDs of the collections to which the search is restricted.

 - :Property:
      facets
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      Index names of the metadata fields that are shown as facets.

 - :Property:
      facetCollections
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      UIDs of the collections that are shown in the collection facet. If empty, all collections are shown.

 - :Property:
      limitFacets
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      15
   :Description:
      Maximum number of values per facet.

 - :Property:
      resetFacets
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show links that remove a selected facet.

 - :Property:
      sortingFacets
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      count
   :Description:
      Sort the facet values by number of hits (``count``) or alphabetically (``index``).

 - :Property:
      suggest
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show suggestions while typing. This requires an index of suggestions, see :ref:`suggest_build`.

 - :Property:
      showLogicalPageField
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Currently without effect.

 - :Property:
      showSingleResult
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Currently without effect.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *List View* plugin that shows the results. If empty, the Search plugin shows them itself.

 - :Property:
      targetPidPageView
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

.. _sru:

SRU Interface
-------------

The SRU plugin serves an SRU 1.2 ``searchRetrieve`` endpoint in the
``dfg-viewer/page`` record schema. It allows a
`DFG-Viewer <https://dfg-viewer.de/>`__ installation to search the fulltext
of this repository's Solr index and to deep-link into the Page View with the
search hits highlighted. Each record describes one hit physical page: the
page number, the URL of the parent METS document, the image width/height of
the page (taken from the OCR data, omitted if the page has no fulltext) and
one ``fulltexthit`` per matched OCR hit with absolute coordinates, a
thumbnail preview and a snippet.

The whole configured Solr core is searched, so the core must be indexed with
OCR fulltext (see the ``solr-ocrhighlighting`` requirement). The plugin has
to be placed on a page of its own: its static TypoScript template switches
the page rendering to raw XML output.

Activating the Plugin
^^^^^^^^^^^^^^^^^^^^^

The following steps are necessary to activate the plugin:

a. Create a new page "SRU" with a free slug (e.g. ``sru``).
b. Create a TypoScript extension template on this page and include the template "SRU Plugin Configuration".
c. Place the "Kitodo: SRU Interface" plugin on the page and select the Solr core to be searched.

A DFG-Viewer instance then points its SRU client at the URL of this page.
The client requests ``searchRetrieve`` results, for example::

    https://example.org/sru/?operation=searchRetrieve&version=1.2&startRecord=1&maximumRecords=10&recordSchema=dfg-viewer/page&query=freiburg

For every hit page, the DFG-Viewer client builds a deep link with the
standard Kitodo.Presentation request parameters: the page's METS URL
(``tx_dlf[id]``), the page number (``tx_dlf[page]``), the highlight boxes
(``tx_dlf[highlight]``) and the page image dimensions (``tx_dlf[origimage]``),
so that the viewer opens the hit page with the matches marked.

FlexForm Configuration
^^^^^^^^^^^^^^^^^^^^^^

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      solrcore
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      (the main Solr core)
   :Description:
      The Solr core to search. If empty, the main Solr core is used, i.e. the
      TypoScript constant ``plugin.tx_dlf.persistence.solrCoreUid``.

 - :Property:
      maximumRecords
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      10
   :Description:
      Default number of records per response. The client's
      ``maximumRecords`` request parameter overrides this value; the number
      of records is capped at 100.

Request Parameters
^^^^^^^^^^^^^^^^^^

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Parameter
   :Description:
      Description

 - :Property:
      operation
   :Description:
      Must be ``searchRetrieve``. Any other value results in a valid
      response with an empty record list.

 - :Property:
      query
   :Description:
      The search phrase for the indexed fulltext. An empty query results in
      an empty record list.

 - :Property:
      recordSchema
   :Description:
      Must be ``dfg-viewer/page``. Any other value results in an empty
      record list.

 - :Property:
      startRecord
   :Description:
      One-based number of the first record to return (default 1).

 - :Property:
      maximumRecords
   :Description:
      Maximum number of records to return (default: the ``maximumRecords``
      FlexForm setting, i.e. 10). The value is capped at 100.

 - :Property:
      version
   :Description:
      Accepted for compatibility (the DFG-Viewer client sends 1.2); not
      evaluated.

Record Format
^^^^^^^^^^^^^

The response is an SRU 1.2 ``searchRetrieveResponse``. Each record contains
a ``page`` element (namespace ``http://dfg-viewer.de/``) with the attributes
``id`` (the page number), and ``width``/``height`` (the page image
dimensions in the coordinate frame of the highlight boxes, omitted if the
page has no OCR data). Its children are a ``parent`` element with the
``url`` attribute (the METS document of the hit page, used for the deep
link) and one ``fulltexthit`` element per OCR hit with the attributes
``x1``, ``y1``, ``x2``, ``y2`` (absolute image coordinates) and ``preview``
(a page thumbnail). A ``fulltexthit`` contains a ``span`` element with a
snippet of the matched text. Example:

.. code-block:: xml

    <srw:searchRetrieveResponse xmlns:srw="http://www.loc.gov/zing/srw/" version="1.2">
      <srw:version>1.2</srw:version>
      <srw:numberOfRecords>1</srw:numberOfRecords>
      <srw:records>
        <srw:record>
          <srw:recordSchema>dfg-viewer/page</srw:recordSchema>
          <srw:recordPacking>xml</srw:recordPacking>
          <srw:recordData>
            <page xmlns="http://dfg-viewer.de/" id="3" width="2481" height="3508">
              <parent url="https://example.org/mets/bestandsdaten/mets.xml"/>
              <fulltexthit x1="139" y1="141" x2="230" y2="157" preview="https://example.org/iiif/.../full.jpg">
                <span>some context <span class="highlight">Freiburg</span> more context</span>
              </fulltexthit>
            </page>
          </srw:recordData>
        </srw:record>
      </srw:records>
    </srw:searchRetrieveResponse>

.. note::

    The response is intentionally emitted with the literal ``srw:`` prefix
    (``<srw:searchRetrieveResponse xmlns:srw="http://www.loc.gov/zing/srw/">``)
    rather than in the standard default namespace, because the DFG-Viewer
    client resolves the response with an XPath query that does not register
    the prefix.

Statistics
----------

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_statistics.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      collections
   :Data Type:
      :ref:`t3tsref:data-type-string` (comma separated list)
   :Default:
   :Description:
      UIDs of the collections that are counted. If empty, all collections are counted.

 - :Property:
      description
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Description:
      Text that is shown. The placeholders ``###TITLES###`` and ``###VOLUMES###`` are replaced by the numbers of titles and volumes.

Table Of Contents
-----------------

Table of Contents plugin renders a table of contents for the current document. The table of contents is generated
based on the structure of the document.

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_tableofcontents.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Description:
      Description

 - :Property:
      excludeOther
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      1
   :Description:
      Show only documents from the selected page.

 - :Property:
      basketButton
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show a button that adds a structure element to the basket.

 - :Property:
      showFull
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Description:
      Show the complete table of contents, instead of only the branch to which the current page belongs.

 - :Property:
      targetBasket
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Basket* plugin.

 - :Property:
      targetPid
   :Data Type:
      :ref:`t3tsref:data-type-integer` (page ID)
   :Default:
   :Description:
      ID of the page with the *Page View* plugin, which opens the documents.

 - :Property:
      titleReplacements
   :Data Type:
      array
   :Default:
      0 {
         type = issue
         fields = type,year
      }
      1 {
         type = volume
         fields = type,volume
      }
   :Description:
      List containing types for which title should be replaced
      when the label is empty. The defined fields are used for
      replacement.

.. _plugin-toolbox:

Toolbox
-------

Toolbox Plugin is a plugin which can be used to display a selection of tools for the current page. The tools must be configured in TypoScript, see the note below.

'tools' is a required property which must contain at least one of the supported tools. The plugin will only be rendered if at least one tool is configured and supported for the current page.

.. note::

   The FlexForm of the plugin stores the selected tools under different names
   (e.g. ``tx_dlf_scoretool``) than those that the plugin evaluates
   (``scoreTool``). Therefore use TypoScript to select the tools.

TypoScript Configuration
^^^^^^^^^^^^^^^^^^^^^^^^

:typoscript:`plugin.tx_dlf_toolbox.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Values:
      Values

 - :Property:
      tools
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
   :Values:
      * annotationTool
      * audioVideoTool
      * fileDownloadTool
      * fulltextDownloadTool
      * fulltextTool
      * imageDownloadTool
      * imageManipulationTool
      * modelDownloadTool
      * multiViewAddSourceTool
      * rotationTool
      * scoreTool
      * searchInDocumentTool
      * viewerSelectionTool
      * zoomTool

 - :Property:
      showAsList
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Values:
      * 0: show tools as single ``<li>`` elements
      * 1: show tools as list inside the ``<ul>`` element

 - :Property:
      solrcore
   :Data Type:
      :ref:`t3tsref:data-type-integer`
   :Default:
      (the main Solr core)
   :Values:
      UID of the Solr core for the ``searchInDocumentTool``. If empty, the main Solr core is used, i.e. the TypoScript constant ``plugin.tx_dlf.persistence.solrCoreUid``.

Tools
^^^^^

All tools are rendered by the single :code:`dlf_toolbox` plugin and are
configured in the same :typoscript:`plugin.tx_dlf_toolbox.settings` block:
the :code:`tools` property selects which tools are shown (comma separated)
and the individual tool options follow as sibling properties. There is no
separate :typoscript:`plugin.tx_dlf_<tool>.` object per tool.

The tools are shown in the order in which they are listed. The names are case
sensitive and must be separated by commas without spaces.

Annotation Tool
~~~~~~~~~~~~~~~

This tool (``annotationTool``) switches the display of annotations on the page image on and off. It is only shown for pages of IIIF documents that have annotations.

Audio Video Tool
~~~~~~~~~~~~~~~~

This tool loads the buttons for the audio label image, equalizer and marker table.

..  code-block:: typoscript
    :caption: Example configuration for Audio Video Tool

    plugin.tx_dlf_toolbox {
        settings {
            tools = audioVideoTool
            # needed for the button of the audio label image
            constants.showAudioLabelImage = 1
        }
    }

Download Tools
~~~~~~~~~~~~~~

There are several tools that offer files for download:

* ``imageDownloadTool``: images of the current page (file groups ``useGroupsDownloadImage``)
* ``fulltextDownloadTool``: plain text of the current page
* ``fileDownloadTool``: files of the page and the whole work, e.g. PDF files (file groups ``useGroupsDownloadFile``)
* ``modelDownloadTool``: 3D model, see below

The file groups are set in the :ref:`extension configuration <extension-configuration>`.

Fulltext Tool
~~~~~~~~~~~~~

This tool adds an activation link for fulltext to the toolbox. If no fulltext is available for the current page, a span-tag is rendered instead.

The default behavior is to show the fulltext after click on the toggle link. There is a TypoScript configuration to show the fulltext initially.

The following settings are part of :typoscript:`plugin.tx_dlf_toolbox.settings.`:

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Values:
      Values

 - :Property:
      activateFullTextInitially
   :Data Type:
      :ref:`t3tsref:data-type-boolean`
   :Default:
      0
   :Values:
      * 0: show fulltext after click on toggle link
      * 1: show fulltext on document load

 - :Property:
      fullTextScrollElement
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      (no default)
   :Values:
      CSS selector of the HTML element that is scrolled to the text line under the mouse pointer

The fulltext is fetched and rendered by JavaScript into the `<div id="tx-dlf-toolbox-fulltext-selection">` of the pageview plugin.

**Please note**: To allow JavaScript fetching the fulltext, the `CORS headers <https://en.wikipedia.org/wiki/Cross-origin_resource_sharing>`_ must be configured appropriate on the providing webserver.

..  code-block:: typoscript
    :caption: Example configuration for Fulltext Tool

    plugin.tx_dlf_toolbox {
        settings {
            tools = fulltextTool
            activateFullTextInitially = 0
            fullTextScrollElement = html, body
            showAsList = 0
        }
    }

Image Tools
~~~~~~~~~~~

These tools add buttons for rotating, zooming and manipulating the image to the toolbox. In this example they are displayed as a list.

..  code-block:: typoscript
    :caption: Example configuration for the image tools

    plugin.tx_dlf_toolbox {
        settings {
            tools = rotationTool,zoomTool,imageManipulationTool
            showAsList = 1
        }
    }

Model Download Tool
~~~~~~~~~~~~~~~~~~~

This tool makes it possible to extract the model URL from the METS file or use the provided model parameter to provide a download URL.

..  code-block:: typoscript
    :caption: Example configuration for Model Download Tool

    plugin.tx_dlf_toolbox {
        settings {
            tools = modelDownloadTool
        }
    }

Multi View Add Source Tool
~~~~~~~~~~~~~~~~~~~~~~~~~~

This tool (``multiViewAddSourceTool``) shows an input field for the URL of a document, which is then opened next to the current one in the :ref:`Multi View <multiview>`.

Score Tool
~~~~~~~~~~

This tool extracts the score from the `SCORE` file group and visualizes the MEI score of current page using `Verovio <https://www.verovio.org/index.xhtml>`_.

The provided MIDI output of `Verovio` is played using the `html-midi-player <https://cifkao.github.io/html-midi-player/>`_

:typoscript:`plugin.tx_dlf_toolbox.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Values:
      Values

 - :Property:
      midiPlayerSoundFont
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Values:
      * `default` or if the property is not set: the MIDI player will use a simple oscillator synth
      * `built-in` or if the property is empty: the built-in sound font (`https://storage.googleapis.com/magentadata/js/soundfonts/sgm_plus`) of MIDI player is used
      *  Custom URL to sound font e.g. `https://storage.googleapis.com/magentadata/js/soundfonts/sgm_plus`

..  code-block:: typoscript
    :caption: Example configuration for Score Tool

    plugin.tx_dlf_toolbox {
        settings {
            tools = scoreTool
            midiPlayerSoundFont = default
        }
    }

Search in Document Tool
~~~~~~~~~~~~~~~~~~~~~~~
This tool adds a possibility to search all appearances of the phrase in the currently displayed document.

The names of the input fields (``*InputName``) have no defaults. They must be set to the values listed below, as shown in the example.

The following settings are part of :typoscript:`plugin.tx_dlf_toolbox.settings.`:

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Default:
      Default
   :Values:
      Values

 - :Property:
      searchUrl
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      (the current page)
   :Values:
      Target URL of the search form

 - :Property:
      documentIdUrlSchema
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:
      (empty)
   :Values:
      Schema for extracting the document ID from the document URL if the document is not stored in the database, e.g. ``https://host.de/items/*id*/record``

 - :Property:
      idInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[id]``

 - :Property:
      pidInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[pid]``

 - :Property:
      queryInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[query]``

 - :Property:
      startInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[start]``

 - :Property:
      pageInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[page]``

 - :Property:
      highlightWordInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[highlight_word]``

 - :Property:
      encryptedInputName
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Default:

   :Values:
      ``tx_dlf[encrypted]``

..  code-block:: typoscript
    :caption: Example configuration for Search In Document Tool

    plugin.tx_dlf_toolbox {
        settings {
            tools = searchInDocumentTool
            idInputName = tx_dlf[id]
            pidInputName = tx_dlf[pid]
            queryInputName = tx_dlf[query]
            startInputName = tx_dlf[start]
            pageInputName = tx_dlf[page]
            highlightWordInputName = tx_dlf[highlight_word]
            encryptedInputName = tx_dlf[encrypted]
        }
    }

Viewer Selection Tool
~~~~~~~~~~~~~~~~~~~~~

This tool can display a selection list of configured 3D viewers (from the "dlf_3d_viewers" directory see :ref:`Embedded 3D Viewer Setup`) that support the current model.

The model URL is extracted from the METS file or taken from the provided model parameter. The extension of the model is extracted from this URL and compared with the supported model formats specified in the respective viewer configuration.

..  code-block:: typoscript
    :caption: Example configuration for Viewer Selection Tool

    plugin.tx_dlf_toolbox {
        settings {
            tools = viewerSelectionTool
        }
    }

.. _Plugin Validation:

Validation
----------

The plugin renders an input field where a METS URL can be entered. After submission, the document is loaded and validated against the :ref:`DOMDocumentValidation Middleware`. For the validation to work, a corresponding configuration (see :ref:`DOMDocumentValidation Middleware Configuration`) must be present in your extension, and the type of this configuration must be provided to the plugin as a required parameter.

:typoscript:`plugin.tx_dlf_validation.settings.`

.. t3-field-list-table::
 :header-rows: 1

 - :Property:
      Property
   :Data Type:
      Data type
   :Description:
      Description

 - :Property:
      type
   :Data Type:
      :ref:`t3tsref:data-type-string`
   :Description:
      Validation configuration type for DOMDocument validation
