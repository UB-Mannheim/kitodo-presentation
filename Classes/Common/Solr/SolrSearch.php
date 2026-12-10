<?php

namespace Kitodo\Dlf\Common\Solr;

use Exception;
use Kitodo\Dlf\Common\AbstractDocument;
use Kitodo\Dlf\Common\Helper;
use Kitodo\Dlf\Common\Indexer;
use Kitodo\Dlf\Common\Solr\SearchResult\ResultDocument;
use Kitodo\Dlf\Domain\Model\Collection;
use Kitodo\Dlf\Domain\Model\Metadata;
use Kitodo\Dlf\Domain\Repository\DocumentRepository;
use Solarium\QueryType\Select\Result\Document;
use TYPO3\CMS\Core\Cache\CacheManager;
use TYPO3\CMS\Core\Log\Logger;
use TYPO3\CMS\Core\Log\LogManager;
use TYPO3\CMS\Core\Utility\GeneralUtility;
use TYPO3\CMS\Core\Utility\MathUtility;
use TYPO3\CMS\Extbase\Persistence\QueryResultInterface;
use TYPO3\CMS\Extbase\Persistence\QueryInterface;

/**
 * Targeted towards being used in ``PaginateController`` (``<f:widget.paginate>``).
 *
 * Notes on implementation:
 * - `Countable`: `count()` returns the number of toplevel documents.
 * - `getNumLoadedDocuments()`: Number of toplevel documents that have been fetched from Solr.
 * - `ArrayAccess`/`Iterator`: Access *fetched* toplevel documents indexed in order of their ranking.
 *
 * @package TYPO3
 * @subpackage dlf
 *
 * @access public
 */
class SolrSearch implements \Countable, \Iterator, \ArrayAccess, QueryResultInterface // @phpstan-ignore-line
{
    /**
     * @access private
     * @var DocumentRepository
     */
    private DocumentRepository $documentRepository;

    /**
     * @access private
     * @var mixed[]|QueryResultInterface<int, Collection>
     */
    private $collections;

    /**
     * @access private
     * @var mixed[]
     */
    private array $settings;

    /**
     * @access private
     * @var mixed[]
     */
    private array $searchParams;

    /**
     * @access private
     * @var QueryResultInterface<int, Metadata>|null
     */
    private ?QueryResultInterface $listedMetadata;

    /**
     * @access private
     * @var QueryResultInterface<int, Metadata>|null
     */
    private ?QueryResultInterface $indexedMetadata;

    /**
     * @access private
     * @var Logger This holds the logger
     */
    private Logger $logger;

    /**
     * @access private
     * @var mixed[]
     */
    private array $params;

    /**
     * @access private
     * @var mixed[]|null
     */
    private ?array $result;

    /**
     * @access private
     * @var int
     */
    protected int $position = 0;

    /**
     * Constructs SolrSearch instance.
     *
     * @access public
     *
     * @param DocumentRepository $documentRepository
     * @param mixed[]|QueryResultInterface<int, Collection> $collections can contain 0, 1 or many Collection objects
     * @param mixed[] $settings
     * @param mixed[] $searchParams
     * @param QueryResultInterface<int, Metadata>|null $listedMetadata
     * @param QueryResultInterface<int, Metadata>|null $indexedMetadata
     *
     * @return void
     */
    public function __construct(
        DocumentRepository $documentRepository,
        array|QueryResultInterface $collections,
        array $settings = [],
        array $searchParams = [],
        ?QueryResultInterface $listedMetadata = null,
        ?QueryResultInterface $indexedMetadata = null
    )
    {
        $this->documentRepository = $documentRepository;
        $this->collections = $collections;
        $this->settings = $settings;
        $this->searchParams = $searchParams;
        $this->listedMetadata = $listedMetadata;
        $this->indexedMetadata = $indexedMetadata;
        $this->logger = GeneralUtility::makeInstance(LogManager::class)->getLogger(static::class);

        $this->documentRepository->useStoragePid((int) $this->settings['storagePid']);
    }

    /**
     * Gets amount of loaded documents.
     *
     * @access public
     *
     * @return int
     */
    public function getNumLoadedDocuments(): int
    {
        return count($this->result['documents']);
    }

    /**
     * Count results.
     *
     * @access public
     *
     * @return int
     */
    public function count(): int
    {
        if ($this->result === null) {
            return 0;
        }

        return $this->result['numberOfToplevels'];
    }

    /**
     * Current result.
     *
     * @access public
     *
     * @return mixed[]
     */
    public function current(): array
    {
        return $this[$this->position];
    }

    /**
     * Current key.
     *
     * @access public
     *
     * @return int
     */
    public function key(): int
    {
        return $this->position;
    }

    /**
     * Next key.
     *
     * @access public
     *
     * @return void
     */
    public function next(): void
    {
        $this->position++;
    }

    /**
     * First key.
     *
     * @access public
     *
     * @return void
     */
    public function rewind(): void
    {
        $this->position = 0;
    }

    /**
     * @access public
     *
     * @return bool
     */
    public function valid(): bool
    {
        return isset($this[$this->position]);
    }

    /**
     * Checks if the document with given offset exists.
     *
     * @access public
     *
     * @param int $offset
     *
     * @return bool
     */
    public function offsetExists($offset): bool
    {
        $idx = $this->result['document_keys'][$offset] ?? null;
        return isset($this->result['documents'][$idx]);
    }

    /**
     * Gets the document with given offset.
     *
     * @access public
     *
     * @param int $offset
     *
     * @return mixed
     */
    #[\ReturnTypeWillChange]
    public function offsetGet($offset)
    {
        $idx = $this->result['document_keys'][$offset] ?? null;
        $document = $this->result['documents'][$idx] ?? null;

        if ($document !== null) {
            // It may happen that a Solr group only includes non-toplevel results,
            // in which case metadata of toplevel entry isn't yet filled.
            if (empty($document['metadata'])) {
                $document['metadata'] = $this->fetchToplevelMetadataFromSolr([
                    'query' => 'uid:' . $document['uid'],
                    'start' => 0,
                    'rows' => 1,
                    'sort' => ['score' => 'desc'],
                ])[$document['uid']] ?? [];
            }

            // get title of parent/grandparent/... if empty
            if (empty($document['title']) && $document['partOf'] > 0) {
                $superiorTitle = AbstractDocument::getTitle($document['partOf'], true);
                if (!empty($superiorTitle)) {
                    $document['title'] = '[' . $superiorTitle . ']';
                }
            }
        }

        return $document;
    }

    /**
     * Not supported.
     *
     * @access public
     *
     * @param int $offset
     * @param int $value
     *
     * @return void
     *
     * @throws \Exception
     */
    public function offsetSet($offset, $value): void
    {
        throw new \Exception("SolrSearch: Modifying result list is not supported");
    }

    /**
     * Not supported.
     *
     * @access public
     *
     * @param int $offset
     *
     * @return void
     *
     * @throws \Exception
     */
    public function offsetUnset($offset): void
    {
        throw new \Exception("SolrSearch: Modifying result list is not supported");
    }

    /**
     * Gets SOLR results.
     *
     * @access public
     *
     * @return mixed
     */
    public function getSolrResults()
    {
        return $this->result['solrResults'];
    }

    /**
     * Gets by UID.
     *
     * @access public
     *
     * @param int $uid
     *
     * @return mixed
     */
    public function getByUid($uid)
    {
        return $this->result['documents'][$uid];
    }

    /**
     * Gets query.
     *
     * @access public
     *
     * @return SolrSearchQuery
     */
    public function getQuery()
    {
        return new SolrSearchQuery($this);
    }

    /**
     * Sets query.
     *
     * @access public
     *
     * @param QueryInterface $query the query
     *
     * @throws Exception not implemented
     *
     * @return void
     */
    public function setQuery(QueryInterface $query): void // @phpstan-ignore-line
    {
        throw new Exception("setQuery not supported on SolrSearch instance");
    }

    /**
     * Gets first.
     *
     * @access public
     *
     * @return SolrSearch
     */
    public function getFirst()
    {
        return $this[0];
    }

    /**
     * Parses results to array.
     *
     * @access public
     *
     * @return mixed[]
     */
    public function toArray(): array
    {
        $documents = [];

        // Iterate through offsetGet() to trigger the lazy lookups that a plain
        // array iteration would skip: it fills in missing toplevel metadata and
        // the parent/grandparent title for documents whose own title is empty.
        $count = count($this->result['documents']);
        for ($i = 0; $i < $count; $i++) {
            $documents[] = $this->offsetGet($i);
        }

        return $documents;
    }

    /**
     * Get total number of hits.
     *
     * This can be accessed in Fluid template using `.numFound`.
     *
     * @access public
     *
     * @return int
     */
    public function getNumFound()
    {
        return $this->result['numFound'];
    }

    /**
     * Prepares SOLR search.
     *
     * @access public
     *
     * @return void
     */
    public function prepare()
    {
        // Prepare query parameters.
        $params = [];
        $matches = [];
        $fields = Solr::getFields();
        $query = '';

        // Set search query.
        if (
            !empty($this->searchParams['fulltext'])
            || preg_match('/' . $fields['fulltext'] . ':\((.*)\)/', trim($this->searchParams['query'] ?? ''), $matches)
        ) {
            // If the query already is a fulltext query e.g using the facets
            $this->searchParams['query'] = empty($matches[1]) ? $this->searchParams['query'] : $matches[1];
            // Search in fulltext field if applicable. Query must not be empty!
            if (!empty($this->searchParams['query'])) {
                $query = $fields['fulltext'] . ':(' . Solr::escapeQuery(trim($this->searchParams['query'])) . ')';
            }
            $params['fulltext'] = true;
        } else {
            $params['filterquery'][]['query'] = '-type:page';
            // Retain given search field if valid.
            if (!empty($this->searchParams['query'])) {
                $query = Solr::escapeQueryKeepField(trim($this->searchParams['query']), $this->settings['storagePid']);
            } else {
                $query = '*';
            }
        }

        // Add extended search query.
        if (
            !empty($this->searchParams['extQuery'])
            && is_array($this->searchParams['extQuery'])
        ) {
            $allowedOperators = ['AND', 'OR', 'NOT'];
            $numberOfExtQueries = count($this->searchParams['extQuery']);
            for ($i = 0; $i < $numberOfExtQueries; $i++) {
                if (!empty($this->searchParams['extQuery'][$i])) {
                    if (
                        in_array($this->searchParams['extOperator'][$i], $allowedOperators)
                    ) {
                        if (!empty($query)) {
                            $query .= ' ' . $this->searchParams['extOperator'][$i] . ' ';
                        }
                        $query .= Indexer::getIndexFieldName($this->searchParams['extField'][$i], $this->settings['storagePid']) . ':(' . Solr::escapeQuery($this->searchParams['extQuery'][$i]) . ')';
                    }
                }
            }
        }

        // Add filter query for date search
        if (!empty($this->searchParams['dateFrom']) && !empty($this->searchParams['dateTo'])) {
            // combine dateFrom and dateTo into range search
            $params['filterquery'][]['query'] = '{!join from=' . $fields['uid'] . ' to=' . $fields['uid'] . '}'. $fields['date'] . ':[' . $this->searchParams['dateFrom'] . ' TO ' . $this->searchParams['dateTo'] . ']';
        }

        // Add filter query for faceting.
        if (isset($this->searchParams['fq']) && is_array($this->searchParams['fq'])) {
            foreach ($this->searchParams['fq'] as $filterQuery) {
                $params['filterquery'][]['query'] = $filterQuery;
            }
        }

        // Add filter query for in-document searching.
        if (
            !empty($this->searchParams['documentId'])
            && MathUtility::canBeInterpretedAsInteger($this->searchParams['documentId'])
        ) {
            // Search in document and all subordinates (valid for up to three levels of hierarchy).
            $params['filterquery'][]['query'] = '_query_:"{!join from='
                . $fields['uid'] . ' to=' . $fields['partof'] . '}'
                . $fields['uid'] . ':{!join from=' . $fields['uid'] . ' to=' . $fields['partof'] . '}'
                . $fields['uid'] . ':' . $this->searchParams['documentId'] . '"' . ' OR {!join from='
                . $fields['uid'] . ' to=' . $fields['partof'] . '}'
                . $fields['uid'] . ':' . $this->searchParams['documentId'] . ' OR '
                . $fields['uid'] . ':' . $this->searchParams['documentId'];
        }

        // if collections are given, we prepare the collection query string
        if (!empty($this->collections)) {
            $lFacet = false;
            if (isset($this->searchParams['fq']) && is_array($this->searchParams['fq'])) {
                $lFacet = true;
            }
            $params['filterquery'][]['query'] = $this->getCollectionFilterQuery($query, $lFacet);
        }

        // Set some query parameters.
        $params['query'] = !empty($query) ? $query : '*';

        $params['sort'] = $this->getSort();
        $params['listMetadataRecords'] = [];

        // Restrict the fields to the required ones.
        // collection (plain stored field) is requested additionally so the hit document
        // can display the collection without the listed-metadata mechanism / reindexing.
        $params['fields'] = 'uid,id,page,title,thumbnail,partof,toplevel,type,structure_path,collection';

        if ($this->listedMetadata) {
            foreach ($this->listedMetadata as $metadata) {
                /** @var Metadata $metadata */
                if ($metadata->getIndexStored() || $metadata->getIndexIndexed()) {
                    $listMetadataRecord = $metadata->getIndexName() . '_' . ($metadata->getIndexTokenized() ? 't' : 'u') . ($metadata->getIndexStored() ? 's' : 'u') . ($metadata->getIndexIndexed() ? 'i' : 'u');
                    $params['fields'] .= ',' . $listMetadataRecord;
                    $params['listMetadataRecords'][$metadata->getIndexName()] = $listMetadataRecord;
                }
            }
        }

        $this->params = $params;

        // Send off query to get total number of search results in advance
        $this->submit(0, 1, false);
    }

    /**
     * Submits SOLR search.
     *
     * @access public
     *
     * @param int $start
     * @param int $rows
     * @param bool $processResults default value is true
     *
     * @return void
     */
    public function submit(int $start, int $rows, bool $processResults = true): void
    {
        $params = $this->params;
        $params['start'] = $start;
        $params['rows'] = $rows;

        // Perform search.
        $result = $this->searchSolr($params);

        // Initialize values
        $documents = [];

        if ($processResults && $result['numFound'] > 0) {
            // flat array with uids from Solr search
            $documentSet = array_unique(array_column($result['documents'], 'uid'));

            if (empty($documentSet)) {
                // return nothing found
                $this->result = ['solrResults' => [], 'documents' => [], 'document_keys' => [], 'numFound' => 0];
                return;
            }

            // get the Extbase document objects for all uids
            $allDocuments = $this->documentRepository->findAllByUids($documentSet);
            $childrenOf = $this->documentRepository->findChildrenOfEach($documentSet);

            foreach ($result['documents'] as $doc) {
                if (empty($documents[$doc['uid']]) && isset($allDocuments[$doc['uid']])) {
                    $documents[$doc['uid']] = $allDocuments[$doc['uid']];
                }
                if (isset($documents[$doc['uid']])) {
                    // Remember the own title of this row (usually empty for "page" rows).
                    // It is used for the search results below, because the block below
                    // may replace $doc['title'] with the inherited parent title, which
                    // must only be displayed on the hit document, not on every page row.
                    $rowTitle = $doc['title'] ?? '';

                    // get title of parent/grandparent/... if empty
                    if (empty($documents[$doc['uid']]['title']) && $documents[$doc['uid']]['partOf'] > 0) {
                        $doc['title'] = $this->getTitleFromPartOf($documents[$doc['uid']]['partOf']);
                        $documents[$doc['uid']]['title'] = $doc['title'];
                    }

                    $this->translateLanguageCode($doc);

                    // Carry over the collection(s) of the row to the hit document.
                    // In a fulltext search each group only contains page rows
                    // (toplevel false), so this cannot rely on the toplevel branch.
                    if (
                        empty($documents[$doc['uid']]['collection'])
                        && !empty($doc['collection'])
                    ) {
                        $documents[$doc['uid']]['collection'] = $doc['collection'];
                    }

                    if ($doc['toplevel'] === false) {
                        // this maybe a chapter, article, ..., year
                        if ($doc['type'] === 'year') {
                            continue;
                        }
                        if (!empty($doc['page'])) {
                            // it's probably a fulltext or metadata search
                            $searchResult = [];
                            $searchResult['page'] = $doc['page'];
                            $searchResult['thumbnail'] = $doc['thumbnail'];
                            $searchResult['structure'] = $doc['type'];
                            // create string(s) from structure path(s)
                            $encodedStructurePaths = $doc['structure_path'] ?? [];
                            if (!is_array($encodedStructurePaths)) {
                                $encodedStructurePaths = [$encodedStructurePaths];
                            }
                            $structurePathStrings = [];
                            foreach ($encodedStructurePaths as $jsonString) {
                                if (!is_string($jsonString) || $jsonString === '') {
                                    continue;
                                }
                                $segments = json_decode($jsonString, true);
                                if ($segments === null && json_last_error() !== JSON_ERROR_NONE) {
                                    continue;
                                }
                                $structurePathLabels = [];
                                foreach ($segments as $currentSegment) {
                                    if (isset($currentSegment['type'])) {
                                        $structurePathLabels[] = Helper::translate($currentSegment['type'], 'tx_dlf_structures', $this->settings['storagePid']);
                                    } elseif (!empty($currentSegment['label'])) {
                                        $structurePathLabels[] = $currentSegment['label'];
                                    }
                                }
                                $structurePathStrings[] = implode(' → ', $structurePathLabels);
                            }
                            $structurePathStrings = array_unique(array_filter(
                                array_map('trim', $structurePathStrings),
                                static fn (string $path): bool => $path !== ''
                            ));
                            $searchResult['structure_path'] = array_values($structurePathStrings);
                            $searchResult['title'] = $rowTitle;
                            foreach ($params['listMetadataRecords'] as $indexName => $solrField) {
                                if (isset($doc['metadata'][$indexName])) {
                                    $searchResult['metadata'][$indexName] = $doc['metadata'][$indexName];
                                }
                            }
                            if (array_key_exists('fulltext', $this->searchParams) && $this->searchParams['fulltext'] == '1') {
                                $searchResult['snippet'] = $doc['snippet'];
                                $searchResult['highlight'] = $doc['highlight'];
                                $searchResult['highlight_word'] = preg_replace(
                                    '/^;|;$/',
                                    '',  // remove ; at beginning or end
                                    preg_replace(
                                        '/;+/',
                                        ';',  // replace any multiple of ; with a single ;
                                        preg_replace(
                                            '/\sAND\s|\sOR\s|\sNOT\s|~\d*|[`{}~!@#$%^&*()_|+?=;:\'",.<>\[\]\\\\-]/',
                                            ';',
                                            $this->searchParams['query']
                                        )
                                    )
                                ); // replace search operators and special characters with ;
                            }
                            $documents[$doc['uid']]['searchResults'][] = $searchResult;
                        }
                    } elseif ($doc['toplevel'] === true) {
                        foreach ($params['listMetadataRecords'] as $indexName => $solrField) {
                            if (isset($doc['metadata'][$indexName])) {
                                $documents[$doc['uid']]['metadata'][$indexName] = $doc['metadata'][$indexName];
                            }
                        }
                        if (!array_key_exists('fulltext', $this->searchParams) || $this->searchParams['fulltext'] != '1') {
                            $documents[$doc['uid']]['page'] = 1;
                            $children = $childrenOf[$doc['uid']] ?? [];
                            $childrenTotal = count($children);
                            // Cap the number of children kept (and thus rendered) per
                            // document. With 0 (default) all children are kept. A
                            // document whose child count exceeds the cap gets a
                            // `childrenTotal` marker so the view can show a notice.
                            $maxChildren = (int)($this->settings['list']['maxChildren'] ?? 0);
                            if ($maxChildren > 0 && $childrenTotal > $maxChildren) {
                                $children = array_slice($children, 0, $maxChildren);
                                $documents[$doc['uid']]['childrenTotal'] = $childrenTotal;
                            }

                            if (!empty($children)) {
                                $childUids = array_map(
                                    static fn (array $docChild): int => (int) $docChild['uid'],
                                    $children
                                );
                                $metadataOf = $this->fetchChildMetadataFromSolr($childUids);

                                foreach ($children as $docChild) {
                                    // We need only a few fields from the children, but we need them as an array.
                                    if (array_key_exists($docChild['uid'], $metadataOf)) {
                                        $childDocument = [
                                            'thumbnail' => $docChild['thumbnail'],
                                            'title' => $docChild['title'],
                                            'structure' => $docChild['structure'],
                                            'metsOrderlabel' => $docChild['metsOrderlabel'],
                                            'uid' => $docChild['uid'],
                                            'metadata' => $metadataOf[$docChild['uid']],
                                        ];
                                        $documents[$doc['uid']]['children'][$docChild['uid']] = $childDocument;
                                    } else {
                                        $this->logger->warning("Child with UID " . $docChild['uid'] . " could not be fetched from Solr");
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        $this->result = ['solrResults' => $result, 'numberOfToplevels' => $result['numberOfToplevels'], 'documents' => $documents, 'document_keys' => array_keys($documents), 'numFound' => $result['numFound']];
    }

    /**
     * Find all listed metadata using specified query params.
     *
     * @access protected
     *
     * @param mixed[] $queryParams
     *
     * @return mixed[]
     */
    protected function fetchToplevelMetadataFromSolr(array $queryParams): array
    {
        // Prepare query parameters.
        $params = $queryParams;
        $metadataArray = [];

        // Set some query parameters.
        $params['listMetadataRecords'] = [];

        // Restrict the fields to the required ones.
        $params['fields'] = 'uid,toplevel';

        if ($this->listedMetadata) {
            foreach ($this->listedMetadata as $metadata) {
                /** @var Metadata $metadata */
                if ($metadata->getIndexStored() || $metadata->getIndexIndexed()) {
                    $listMetadataRecord = $metadata->getIndexName() . '_' . ($metadata->getIndexTokenized() ? 't' : 'u') . ($metadata->getIndexStored() ? 's' : 'u') . ($metadata->getIndexIndexed() ? 'i' : 'u');
                    $params['fields'] .= ',' . $listMetadataRecord;
                    $params['listMetadataRecords'][$metadata->getIndexName()] = $listMetadataRecord;
                }
            }
        }
        // Set filter query to just get toplevel documents.
        $params['filterquery'][] = ['query' => 'toplevel:true'];

        // Perform search.
        $result = $this->searchSolr($params);

        foreach ($result['documents'] as $doc) {
            $this->translateLanguageCode($doc);
            $metadataArray[$doc['uid']] = $doc['metadata'] ?? null;
        }

        return $metadataArray;
    }

    /**
     * Fetch the metadata of given child documents from Solr.
     *
     * Children are looked up by their explicit (and authoritative) database uids
     * instead of a `partof:<parent>` query. That query used to be paginated in
     * windows sized from the *database* child count; whenever the Solr index
     * contained additional top-level documents for the same `partof` (e.g. stale
     * duplicates left over from a re-index) the `rows`/`start` window no longer
     * covered every database child and the out-of-window ones were silently
     * dropped. Selecting the children by their exact `uid:` list is independent
     * of both the index contents of other documents and of their order, so no
     * child can be lost.
     *
     * @access protected
     *
     * @param int[] $uids of the child documents
     *
     * @return array<int, mixed[]> The metadata keyed by child uid
     */
    protected function fetchChildMetadataFromSolr(array $uids): array
    {
        if (empty($uids)) {
            return [];
        }

        $fields = 'uid,toplevel';
        $listMetadataRecords = [];
        if ($this->listedMetadata) {
            foreach ($this->listedMetadata as $metadata) {
                /** @var Metadata $metadata */
                if ($metadata->getIndexStored() || $metadata->getIndexIndexed()) {
                    $listMetadataRecord = $metadata->getIndexName() . '_' . ($metadata->getIndexTokenized() ? 't' : 'u') . ($metadata->getIndexStored() ? 's' : 'u') . ($metadata->getIndexIndexed() ? 'i' : 'u');
                    $fields .= ',' . $listMetadataRecord;
                    $listMetadataRecords[$metadata->getIndexName()] = $listMetadataRecord;
                }
            }
        }

        $uidsQuery = 'uid:(' . implode(' OR ', array_map(
            static fn (int $uid): string => (string) $uid,
            $uids
        )) . ')';

        $result = $this->searchSolr([
            'query' => $uidsQuery,
            'filterquery' => [['query' => 'toplevel:true']],
            'fields' => $fields,
            'listMetadataRecords' => $listMetadataRecords,
            'start' => 0,
            'rows' => count($uids),
        ]);

        $metadataArray = [];
        foreach ($result['documents'] as $doc) {
            $this->translateLanguageCode($doc);
            $metadataArray[$doc['uid']] = $doc['metadata'] ?? null;
        }

        return $metadataArray;
    }

    /**
     * Above this number of matching Solr documents, OCR highlighting is
     * disabled for the search. Computing OCR highlight coordinates for a very
     * large number of matched pages (and serializing them) is the dominant
     * cost of fulltext queries and yields no benefit for the user, because
     * the result list itself cannot display all of them.
     *
     * @access protected
     */
    protected const OCR_HIGHLIGHTING_MATCHES_LIMIT = 20000;

    /**
     * Processes a search request
     *
     * @access protected
     *
     * @param mixed[] $parameters Additional search parameters
     * @param bool $enableCache Enable caching of Solr requests
     *
     * @return mixed[] The Apache Solr Documents that were fetched
     */
    protected function searchSolr(array $parameters = [], bool $enableCache = true): array
    {
        // Set query.
        $parameters['query'] = $parameters['query'] ?? '*';
        $parameters['filterquery'] = $parameters['filterquery'] ?? [];

        // Perform Solr query.
        // Instantiate search object.
        $solr = Solr::getInstance($this->settings['solrcore']);
        if (!$solr->ready) {
            Helper::error('Apache Solr not available');
            return [
                'documents' => [],
                'numberOfToplevels' => 0,
                'numFound' => 0,
            ];
        }

        $cacheIdentifier = '';
        $cache = null;
        // Calculate cache identifier.
        if ($enableCache === true) {
            $cacheIdentifier = Helper::digest($solr->core . print_r($parameters, true)) ?: '';
            $cache = GeneralUtility::makeInstance(CacheManager::class)->getCache('tx_dlf_solr');
        }
        $resultSet = [
            'documents' => [],
            'numberOfToplevels' => 0,
            'numFound' => 0,
        ];
        if ($enableCache === false || $cache->get($cacheIdentifier) === false) {
            $selectQuery = $solr->service->createSelect($parameters);

            $edismax = $selectQuery->getEDisMax();

            $edismax->setQueryFields($this->getQueryFields());

            $grouping = $selectQuery->getGrouping();
            $grouping->addField('uid');
            $grouping->setLimit(100); // Results in group (TODO: check)
            $grouping->setNumberOfGroups(true);

            $fulltextExists = $parameters['fulltext'] ?? false;
            // OCR highlighting computes highlight coordinates for every matching
            // page, which is prohibitively expensive for huge result sets (a
            // common single word can return more than a million page matches).
            // Count the matches cheaply first and only enable OCR highlighting
            // while the result set is small enough to be useful.
            $useOcrHighlighting = $fulltextExists === true
                && $this->shouldUseOcrHighlighting($solr, $parameters);
            // Even when computing OCR highlight coordinates is too expensive, a
            // plain highlight (no coordinates) is cheap and keeps a result
            // snippet available for the list view.
            $usePlainHighlighting = $fulltextExists === true && !$useOcrHighlighting;

            if ($useOcrHighlighting || $usePlainHighlighting) {
                // The highlighting component is required for snippet generation
                $selectQuery->getHighlighting();
            }

            $solrRequest = $solr->service->createRequest($selectQuery);

            if ($useOcrHighlighting) {
                // Cap the total amount of highlighted text returned (default: unlimited)
                $solrRequest->addParam('hl.maxTotalChars', (string) 5000);
                // Stop analyzing terms past this offset (default: unlimited)
                $solrRequest->addParam('hl.maxAnalyzedOffset', (string) 1000);
                // field for which highlighting is going to be performed,
                // is required if you want to have OCR highlighting
                $solrRequest->addParam('hl.ocr.fl', 'fulltext');
                // return the coordinates of highlighted search as absolute coordinates
                $solrRequest->addParam('hl.ocr.absoluteHighlights', 'on');
                // max amount of snippets for a single page
                $solrRequest->addParam('hl.snippets', '20');
                // we store the fulltext on page level and can disable this option
                $solrRequest->addParam('hl.ocr.trackPages', 'off');
            } elseif ($usePlainHighlighting) {
                $solrRequest->addParam('hl', 'on');
                $solrRequest->addParam('hl.fl', 'fulltext');
                $solrRequest->addParam('hl.snippets', '1');
                $solrRequest->addParam('hl.fragsize', '350');
                // Stop analyzing terms past this offset (default: unlimited)
                $solrRequest->addParam('hl.maxAnalyzedOffset', '20000');
                $solrRequest->addParam('hl.maxTotalChars', (string) 8000);
            }

            // Perform search for all documents with the same uid that either fit to the search or marked as toplevel.
            $response = $solr->service->executeRequest($solrRequest);
            // return empty resultSet on error-response
            if ($response->getStatusCode() == 400) {
                return $resultSet;
            }
            $result = $solr->service->createResult($selectQuery, $response);

            // TODO: Call to an undefined method Solarium\Core\Query\Result\ResultInterface::getGrouping().
            // @phpstan-ignore-next-line
            $uidGroup = $result->getGrouping()->getGroup('uid');
            $resultSet['numberOfToplevels'] = $uidGroup->getNumberOfGroups();
            $resultSet['numFound'] = $uidGroup->getMatches();
            $highlighting = [];
            if ($useOcrHighlighting || $usePlainHighlighting) {
                $data = $result->getData();
                $highlighting = $useOcrHighlighting
                    ? ($data['ocrHighlighting'] ?? [])
                    : ($data['highlighting'] ?? []);
            }
            $fields = Solr::getFields();

            foreach ($uidGroup as $group) {
                foreach ($group as $record) {
                    $resultSet['documents'][] = $this->getDocument($record, $highlighting, $fields, $parameters);
                }
            }

            // Save value in cache.
            if (!empty($resultSet['documents']) && $enableCache === true) {
                $cache->set($cacheIdentifier, $resultSet);
            }
        } else {
            // Return cache hit.
            $resultSet = $cache->get($cacheIdentifier);
        }
        return $resultSet;
    }

    /**
     * Decide whether OCR highlighting is affordable for this query.
     *
     * A cheap `rows=0` Solr query counts the matching documents. If the result
     * set is larger than {@see self::OCR_HIGHLIGHTING_MATCHES_LIMIT} the
     * expensive OCR highlighting is skipped; the search result is then rendered
     * without snippet/highlight data. On any error the count falls back to
     * highlighting as before.
     *
     * @access private
     *
     * @param Solr $solr The Solr service
     * @param mixed[] $parameters The Solr search parameters (query, filterquery, ...)
     *
     * @return bool Whether OCR highlighting should be enabled
     */
    private function shouldUseOcrHighlighting(Solr $solr, array $parameters): bool
    {
        $query = $parameters['query'] ?? '*';
        $matches = $this->matchDocumentsCount($solr, $parameters);
        if ($matches === false) {
            return true;
        }
        if ($matches > self::OCR_HIGHLIGHTING_MATCHES_LIMIT) {
            $this->logger->notice(
                'Skipping OCR highlighting for fulltext query "' . $query . '": '
                . $matches . ' matching documents exceed the limit of '
                . self::OCR_HIGHLIGHTING_MATCHES_LIMIT
            );
        }
        return $matches <= self::OCR_HIGHLIGHTING_MATCHES_LIMIT;
    }

    /**
     * Count matching documents with a cheap `rows=0` Solr query.
     *
     * The query is built the same way as the regular search
     * ({@see self::searchSolr()}) but returns no documents and no grouping or
     * highlighting, so it stays fast for very large result sets (typically
     * well under one second).
     *
     * @access private
     *
     * @param Solr $solr The Solr service
     * @param mixed[] $parameters The Solr search parameters (query, filterquery, ...)
     *
     * @return int|false The number of matching documents, or false on error
     */
    private function matchDocumentsCount(Solr $solr, array $parameters): int|false
    {
        try {
            $selectQuery = $solr->service->createSelect($parameters);
            $selectQuery->getEDisMax()->setQueryFields($this->getQueryFields());
            $selectQuery->setRows(0);
            $result = $solr->service->select($selectQuery);
            return $result->getNumFound() ?? 0;
        } catch (\Throwable $exception) {
            $this->logger->warning(
                'Could not determine match count for OCR highlighting decision, '
                . 'using OCR highlighting: ' . $exception->getMessage()
            );
            return false;
        }
    }

    /**
     * Get collection filter query for search.
     *
     * @access private
     *
     * @param string $query
     * @param bool $lFacet when a facet is clicked
     *
     * @return string
     */
    private function getCollectionFilterQuery(string $query, bool $lFacet): string
    {
        $listsRootDocumentsOnly = $this->listsRootDocumentsOnly($query, $lFacet);

        $this->filterCollections();
        [
            $collectionsQueryString,
            $virtualCollectionsQueryString,
            $joinedCollectionQueryStrings,
        ] = $this->collectCollectionQueries($listsRootDocumentsOnly);

        // join-based virtual collections: combine the collected query strings into
        // a single joined clause that has to lead the resulting filter query
        $joinedCollectionQueryString = Solr::combineJoinedCollections($joinedCollectionQueryStrings, $this->logger);

        if (empty($joinedCollectionQueryString)) {
            // combine both query strings into a single filterquery via OR if both are given, otherwise pass either of those
            return implode(' OR ', array_filter([$collectionsQueryString, $virtualCollectionsQueryString]));
        }

        // A joined clause must lead the clause, so it is passed through unchanged;
        // any regular/virtual collection query is OR-combined behind it (already
        // parenthesised above, the join must not be parenthesised).
        $remainder = implode(' OR ', array_filter([$collectionsQueryString, $virtualCollectionsQueryString]));

        return empty($remainder) ? $joinedCollectionQueryString : $joinedCollectionQueryString . ' OR ' . $remainder;
    }

    /**
     * Check if plain browsing (no search term, no facet clicked) is requested;
     * in that case only root documents are listed. A search of '*' is the
     * site-wide browse query and is treated like no query at all.
     *
     * @access private
     *
     * @param string $query the search term
     * @param bool $lFacet when a facet is clicked
     *
     * @return bool
     */
    private function listsRootDocumentsOnly(string $query, bool $lFacet): bool
    {
        return (empty($query) || $query === '*') && !$lFacet;
    }

    /**
     * Collect the query strings of the configured collections and classify them
     * into regular collections (index name), plain virtual collections (index
     * search) and join-based virtual collections, each already wrapped in the
     * parentheses the combined filter query requires.
     *
     * @access private
     *
     * @param bool $listsRootDocumentsOnly plain browsing restricts the root documents
     *
     * @return array{0: string, 1: string, 2: string[]} [collectionsQueryString, virtualCollectionsQueryString, joinedCollectionQueryStrings]
     */
    private function collectCollectionQueries(bool $listsRootDocumentsOnly): array
    {
        $collectionsQueryString = '';
        $virtualCollectionsQueryString = '';
        $joinedCollectionQueryStrings = [];

        foreach ($this->collections as $collection) {
            if (!$collection->getIndexSearch()) {
                $collectionsQueryString .= empty($collectionsQueryString) ? '"' . $collection->getIndexName() . '"' : ' OR "' . $collection->getIndexName() . '"';
                continue;
            }
            if (!str_contains($collection->getIndexSearch(), '{!join')) {
                $virtualCollectionsQueryString .= empty($virtualCollectionsQueryString) ? '(' . $collection->getIndexSearch() . ')' : ' OR (' . $collection->getIndexSearch() . ')';
                continue;
            }
            // A Solr local parameter block such as a {!join} may only appear as the
            // leading, unparenthesised token of a clause: wrapping it in parentheses,
            // OR-combining it behind another query or combining it with a second join
            // would make the whole clause unparseable. Join-based collections are therefore
            // collected and merged into a single joined clause later; for plain browsing,
            // which only lists the root documents that the reference part alone would
            // already reach, the block is dropped instead.
            if ($listsRootDocumentsOnly) {
                $strippedIndexSearch = $this->stripJoinLocalParameters($collection->getIndexSearch());
                $virtualCollectionsQueryString .= empty($virtualCollectionsQueryString) ? "(" . $strippedIndexSearch . ")" : ' OR (' . $strippedIndexSearch . ')';
                continue;
            }
            $joinedCollectionQueryStrings[] = $collection->getIndexSearch();
        }

        // distinguish between simple collection browsing and actual searching within the collection(s)
        if (!empty($collectionsQueryString)) {
            $collectionsQueryString = '(collection_faceting:(' . $collectionsQueryString . ')';
            if ($listsRootDocumentsOnly) {
                $collectionsQueryString .= ' AND toplevel:true AND partof:0';
            }
            $collectionsQueryString .= ')';
        }

        // virtual collections might query documents that are neither toplevel:true nor partof:0 and need to be searched separately
        if (!empty($virtualCollectionsQueryString)) {
            $virtualCollectionsQueryString = '(' . $virtualCollectionsQueryString . ')';
            // like for regular collections: plain browsing (no search, no facet) lists root documents only
            if ($listsRootDocumentsOnly) {
                $virtualCollectionsQueryString = '(' . $virtualCollectionsQueryString . ' AND toplevel:true AND partof:0)';
            }
        }

        return [$collectionsQueryString, $virtualCollectionsQueryString, $joinedCollectionQueryStrings];
    }

    /**
     * Strip leading Solr local parameter blocks (e.g. {!join ...}) including any
     * leading whitespace, so that only the reference query of a join-based
     * virtual collection query string remains.
     *
     * @access private
     *
     * @param string $query the virtual collection query string
     *
     * @return string the query string without leading local parameter blocks
     */
    private function stripJoinLocalParameters(string $query): string
    {
        return trim(preg_replace('/^(\s*\{\![^}]*\})+/', '', $query));
    }

    /**
     * Get query fields from indexed metadata
     * or return "defualt" if indexed metadata is empty.
     *
     * @access private
     *
     * @return string
     */
    private function getQueryFields(): string
    {
        $queryFields = 'default ';

        if ($this->indexedMetadata) {
            foreach ($this->indexedMetadata as $metadata) {
                /** @var Metadata $metadata */
                if ($metadata->getIndexIndexed()) {
                    $listMetadataRecord = $metadata->getIndexName() . '_' . ($metadata->getIndexTokenized() ? 't' : 'u') . ($metadata->getIndexStored() ? 's' : 'u') . 'i';
                    $queryFields .= $listMetadataRecord . '^' . $metadata->getIndexBoost() . ' ';
                }
            }
        }

        return $queryFields;
    }

    /**
     * Filter collections to avoid null values.
     *
     * @access private
     *
     * @return void
     */
    private function filterCollections(): void
    {
        if (is_array($this->collections)) {
            $this->collections = array_filter($this->collections, fn ($value) => $value !== null);
        }
    }

    /**
     * Get sort order of the results as given or by title as default.
     *
     * @access private
     *
     * @return array<string, string>
     */
    private function getSort(): array
    {
        $orderBy = $this->searchParams['orderBy'] ?? '';
        $order = $this->searchParams['order'] ?? 'asc';

        if (!empty($orderBy)) {
            // For field-based sorting the group order is taken from the minimum
            // of the sort field over ALL matching documents of a group (the
            // results are grouped by uid), so a stray child value - e.g. a month
            // or day node carrying a short title_sorting - would drag the whole
            // toplevel document out of its rightful position. Leading with
            // `toplevel desc` makes Solr anchor each group on its toplevel
            // document, so the group is ordered by the toplevel's own value.
            // Relevance (score) is left untouched: there the group must be
            // anchored on the best-matching page, not on the toplevel row.
            if ($orderBy !== 'score') {
                return [
                    'toplevel' => 'desc',
                    $orderBy => $order,
                ];
            }

            return [
                $orderBy => $order,
            ];
        }

        return [
            'score' => 'desc',
            'year_sorting' => 'asc',
            'title_sorting' => 'asc',
            'volume_sorting' => 'asc'
        ];
    }

    /**
     * Gets a document
     *
     * @access private
     *
     * @param Document $record
     * @param mixed[] $highlighting
     * @param string[] $fields
     * @param mixed[] $parameters
     *
     * @return array<string, mixed> The Apache Solr Documents that were fetched
     */
    private function getDocument(Document $record, array $highlighting, array $fields, array $parameters): array
    {
        $resultDocument = new ResultDocument($record, $highlighting, $fields);

        $document = [
            'id' => $resultDocument->getId(),
            'page' => $resultDocument->getPage(),
            'snippet' => $resultDocument->getSnippets(),
            'thumbnail' => $resultDocument->getThumbnail(),
            'title' => $resultDocument->getTitle(),
            'toplevel' => $resultDocument->getToplevel(),
            'type' => $resultDocument->getType(),
            'structure_path' => $resultDocument->getStructurePath(),
            'uid' => !empty($resultDocument->getUid()) ? $resultDocument->getUid() : $parameters['uid'],
            'highlight' => $resultDocument->getHighlightsIds(),
        ];

        // Carry over the plain stored collection(s) of the row (requested in
        // prepare()) so the hit document can display them without reindexing.
        if (!empty($record['collection'])) {
            $document['collection'] = $record['collection'];
        }

        foreach ($parameters['listMetadataRecords'] as $indexName => $solrField) {
            if (!empty($record->$solrField)) {
                $document['metadata'][$indexName] = $record->$solrField;
            }
        }

        return $document;
    }

    /**
     * Translate language code if applicable.
     *
     * @access private
     *
     * @param mixed[] &$doc document array
     *
     * @return void
     */
    private function translateLanguageCode(array &$doc): void
    {
        if (is_array($doc['metadata'] ?? null) && array_key_exists('language', $doc['metadata'])) {
            foreach ($doc['metadata']['language'] as $indexName => $language) {
                $doc['metadata']['language'][$indexName] = Helper::getLanguageName($language);
            }
        }
    }

    /**
     * Gets the title of the superior document (parent/grandparent/...) enclosed in square brackets.
     *
     * @access private
     *
     * @param int $partOf UID of the superior document
     *
     * @return string The bracketed superior title or an empty string if none was found
     */
    private function getTitleFromPartOf(int $partOf): string
    {
        $title = '';
        $superiorTitle = AbstractDocument::getTitle($partOf, true);
        if (!empty($superiorTitle)) {
            $title = '[' . $superiorTitle . ']';
        }
        return $title;
    }

}
