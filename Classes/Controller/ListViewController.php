<?php

/**
 * (c) Kitodo. Key to digital objects e.V. <contact@kitodo.org>
 *
 * This file is part of the Kitodo and TYPO3 projects.
 *
 * @license GNU General Public License version 3 or later.
 * For the full copyright and license information, please read the
 * LICENSE.txt file that was distributed with this source code.
 */

namespace Kitodo\Dlf\Controller;

use Kitodo\Dlf\Common\SolrPaginator;
use Psr\Http\Message\ResponseInterface;
use TYPO3\CMS\Core\Pagination\SimplePagination;
use Kitodo\Dlf\Domain\Repository\MetadataRepository;
use Kitodo\Dlf\Domain\Repository\CollectionRepository;

/**
 * Controller class for the plugin 'ListView'.
 *
 * @package TYPO3
 * @subpackage dlf
 *
 * @access public
 */
class ListViewController extends AbstractController
{
    /**
     * @access protected
     * @var CollectionRepository
     */
    protected CollectionRepository $collectionRepository;

    /**
     * @access public
     *
     * @param CollectionRepository $collectionRepository
     *
     * @return void
     */
    public function injectCollectionRepository(CollectionRepository $collectionRepository): void
    {
        $this->collectionRepository = $collectionRepository;
    }

    /**
     * @access protected
     * @var MetadataRepository
     */
    protected MetadataRepository $metadataRepository;

    /**
     * @access public
     *
     * @param MetadataRepository $metadataRepository
     *
     * @return void
     */
    public function injectMetadataRepository(MetadataRepository $metadataRepository): void
    {
        $this->metadataRepository = $metadataRepository;
    }

    /**
     * @access protected
     * @var mixed[] of the current search parameters
     */
    protected $search;

    /**
     * The main method of the plugin
     *
     * @access public
     *
     * @return ResponseInterface the response
     */
    public function mainAction(): ResponseInterface
    {
        $this->search = $this->getArrayParameterSafely('search');

        // PRG: if the sort form was submitted via POST, redirect to a GET URL so the
        // sort parameters (and other search parameters) are reflected in the URL.
        if ($this->request->getMethod() === 'POST' && !empty($this->search)) {
            return $this->redirect('main', null, null, ['search' => $this->search]);
        }

        // Default sort for collection browsing: ascending title, unless the
        // user chose another sort field or a fulltext search is active
        // (fulltext keeps its relevance ordering).
        if (!empty($this->search) && empty($this->search['orderBy']) && empty($this->search['fulltext'])) {
            $this->search['orderBy'] = 'title_sorting';
            $this->search['order'] = 'asc';
        }

        // Cap the number of children rendered per result document in a search.
        // Toplevel documents with many children (e.g. newspaper year volumes
        // with ~300 daily issues) would otherwise render hundreds of child
        // rows per hit and balloon the page (multi-MB HTML, ~30 s render).
        // Collection browsing (no query / fulltext) stays uncapped.
        // The cap is configurable via TypoScript
        // (plugin.tx_dlf_listview.settings.list.maxChildren, default 25);
        // 0 disables the cap.
        $isSearch = !empty($this->search['query']) || !empty($this->search['fulltext']);
        $maxChildren = (int)($this->settings['list']['maxChildren'] ?? 0);
        $this->settings['list']['maxChildren'] = $isSearch ? $maxChildren : 0;

        $this->collectionRepository->useStoragePid($this->settings['storagePid']);
        $this->metadataRepository->useStoragePid($this->settings['storagePid']);

        // extract collection(s) from collection parameter
        $collections = [];
        if (array_key_exists('collection', $this->search)) {
            foreach (explode(',', $this->search['collection']) as $collectionEntry) {
                $collections[] = $this->collectionRepository->findByUid((int) $collectionEntry);
            }
        }

        // Get current page from request data because the parameter is shared between plugins
        $currentPage = $this->requestData['page'] ?? 1;

        // get all sortable metadata records
        $sortableMetadata = $this->metadataRepository->findBy(['isSortable' => true]);

        // get all metadata records to be shown in results (ordered by `sorting` field)
        $listedMetadata = $this->metadataRepository->findBySettings(['is_listed' => true]);

        // get all indexed metadata fields
        $indexedMetadata = $this->metadataRepository->findBy(['indexIndexed' => true]);

        $solrResults = null;
        $numResults = 0;
        if (!empty($this->search)) {
            $solrResults = $this->documentRepository->findSolrByCollections($collections, $this->settings, $this->search, $listedMetadata, $indexedMetadata);
            $numResults = $solrResults->getNumFound();

            $itemsPerPage = $this->settings['list']['paginate']['itemsPerPage'] ?? 25;
            $solrPaginator = new SolrPaginator($solrResults, $currentPage, $itemsPerPage);
            $simplePagination = new SimplePagination($solrPaginator);

            $pagination = $this->buildSimplePagination($simplePagination, $solrPaginator);
            $this->view->assignMultiple([ 'pagination' => $pagination, 'paginator' => $solrPaginator ]);
        }

        $this->view->assign('documents', $solrResults);
        $this->view->assign('numResults', $numResults);
        $this->view->assign('maxChildren', $this->settings['list']['maxChildren'] ?? 0);
        $this->view->assign('page', $currentPage);
        $this->view->assign('lastSearch', $this->search);
        $this->view->assign('sortableMetadata', $sortableMetadata);
        $this->view->assign('listedMetadata', $listedMetadata);
$this->view->assign('requestData', $this->requestData);
        $this->view->assign('uniqueId', $this->uniqueId);
        $this->view->assign('currentCollection', $collections);

        return $this->htmlResponse();
    }
}
