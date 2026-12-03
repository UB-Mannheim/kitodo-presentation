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

namespace Kitodo\Dlf\Common;

use Psr\Container\ContainerInterface;
use Psr\EventDispatcher\EventDispatcherInterface;
use Psr\Http\Message\ServerRequestInterface;
use TYPO3\CMS\Core\Context\Context;
use TYPO3\CMS\Core\Http\ServerRequest;
use TYPO3\CMS\Core\Information\Typo3Version;
use TYPO3\CMS\Core\Routing\PageArguments;
use TYPO3\CMS\Core\Site\SiteFinder;
use TYPO3\CMS\Core\TypoScript\FrontendTypoScript;
use TYPO3\CMS\Core\TypoScript\IncludeTree\SysTemplateRepository;
use TYPO3\CMS\Core\TypoScript\IncludeTree\SysTemplateTreeBuilder;
use TYPO3\CMS\Core\TypoScript\IncludeTree\Traverser\ConditionVerdictAwareIncludeTreeTraverser;
use TYPO3\CMS\Core\TypoScript\IncludeTree\Traverser\IncludeTreeTraverser;
use TYPO3\CMS\Core\TypoScript\Tokenizer\LossyTokenizer;
use TYPO3\CMS\Core\Utility\GeneralUtility;
use TYPO3\CMS\Core\Utility\RootlineUtility;
use TYPO3\CMS\Frontend\Authentication\FrontendUserAuthentication;
use TYPO3\CMS\Frontend\Controller\TypoScriptFrontendController;

/**
 * Helper class that allows to access TypoScript from backend.
 */
class TypoScriptHelper
{
    public function __construct(
        private readonly ContainerInterface $container,
        private readonly EventDispatcherInterface $eventDispatcher,
        private readonly SysTemplateTreeBuilder $treeBuilder,
        private readonly LossyTokenizer $tokenizer,
        private readonly IncludeTreeTraverser $includeTreeTraverser,
        private readonly ConditionVerdictAwareIncludeTreeTraverser $includeConditionVerdictAware,
        private readonly SysTemplateRepository $sysTemplateRepository,
    )
    {
        // empty
    }

    /**
     * Return frontend typoScript for the site root for Typo3 v13.
     *
     * @access public
     *
     * @param int $pid
     *
     * @return FrontendTypoScript
     */
    public function getFrontendTypoScriptV13(int $pid): FrontendTypoScript
    {
        $siteFinder = GeneralUtility::makeInstance(SiteFinder::class);
        $site = $siteFinder->getSiteByPageId($pid);

        $rootLine = GeneralUtility::makeInstance(RootlineUtility::class, $pid)->get();
        $sysTemplateRows = $this->sysTemplateRepository->getSysTemplateRowsByRootline($rootLine);

        $frontendTypoScriptFactory = GeneralUtility::makeInstance(
            \TYPO3\CMS\Core\TypoScript\FrontendTypoScriptFactory::class,
            $this->container,
            $this->eventDispatcher,
            $this->treeBuilder,
            $this->tokenizer,
            $this->includeTreeTraverser,
            $this->includeConditionVerdictAware,
        );

        $expressionMatcherVariables = $this->buildExpressionMatcherVariables($pid, $rootLine, $site);

        $frontendTypoScript = $frontendTypoScriptFactory->createSettingsAndSetupConditions(
            $site,
            $sysTemplateRows,
            $expressionMatcherVariables,
            null,
        );

        return $frontendTypoScriptFactory->createSetupConfigOrFullSetup(
            true,
            $frontendTypoScript,
            $site,
            $sysTemplateRows,
            $expressionMatcherVariables,
            '0',
            null,
            null,
        );
    }

    /**
     * Build the expression matcher variables for TypoScript condition evaluation.
     *
     * Without a valid page record and rootline the condition matcher cannot
     * evaluate conditions referring to "page" or "tree" (and "request" stays
     * empty), causing repeated parse errors in the log.
     *
     * @param int $pid
     * @param array<int, array<string, mixed>> $rootLine
     * @param \TYPO3\CMS\Core\Site\Entity\SiteInterface $site
     *
     * @return array<string, mixed>
     */
    private function buildExpressionMatcherVariables(int $pid, array $rootLine, \TYPO3\CMS\Core\Site\Entity\SiteInterface $site): array
    {
        $topDownRootLine = $rootLine;
        ksort($topDownRootLine);

        $variables = [
            'pageId' => $pid,
            'page' => [],
            'fullRootLine' => $topDownRootLine,
            'localRootLine' => $topDownRootLine,
            'site' => $site,
            'siteLanguage' => $site->getDefaultLanguage(),
            'tsfe' => null,
        ];

        if (!empty($topDownRootLine)) {
            $variables['page'] = $topDownRootLine[array_key_last($topDownRootLine)];
        }

        $request = $GLOBALS['TYPO3_REQUEST'] ?? null;
        if ($request instanceof ServerRequestInterface) {
            $variables['request'] = $request;
        }

        return $variables;
    }

    /**
     * Return the frontend typoScript for the site root for Typo3 v12.
     *
     * @access public
     *
     * @param int $pid page id
     *
     * @return FrontendTypoScript the frontend typoscript of the site root
     */
    public static function getFrontendTypoScriptV12(int $pid): FrontendTypoScript
    {
        $siteFinder = GeneralUtility::makeInstance(SiteFinder::class);
        $site = $siteFinder->getSiteByPageId($pid);
        $rootLine = GeneralUtility::makeInstance(RootlineUtility::class, $pid)->get();

        $typoScriptFrontendController = GeneralUtility::makeInstance(
            TypoScriptFrontendController::class,
            GeneralUtility::makeInstance(Context::class),
            $site,
            $site->getDefaultLanguage(),
            GeneralUtility::makeInstance(PageArguments::class, $pid, '', []),
            GeneralUtility::makeInstance(FrontendUserAuthentication::class),
        );

        $typoScriptFrontendController->rootLine = $rootLine;
        $request = new ServerRequest();
        $request = $typoScriptFrontendController->getFromCache($request);
        $typoScriptFrontendController->releaseLocks();

        return $request->getAttribute('frontend.typoscript');
    }

    /**
     * Get frontend TypoScript from site root.
     *
     * Note: When upgrading Typo3, maybe use site settings to store storagePid, see:
     * https://docs.typo3.org/permalink/t3coreapi:sitehandling-settings
     *
     * @access public
     *
     * @param int $pid page id
     *
     * @return FrontendTypoScript the frontend typoscript of the site root
     */
    public static function getFrontendTypoScript(int $pid): FrontendTypoScript
    {
        // The EL conditions (getDocumentType/isAudio/isVideo) call this several
        // times per request; each call rebuilt a full FrontendTypoScript by
        // re-parsing all raw .typoscript files (~3 s). Memoize per request: the
        // routing attribute object is stable across the request and is not
        // replaced by withAttribute(); reset the memo when it changes so the
        // static never leaks a stale FrontendTypoScript across requests.
        static $currentRouting = null;
        static $memo = [];
        $request = $GLOBALS['TYPO3_REQUEST'] ?? null;
        $routing = $request instanceof ServerRequestInterface ? $request->getAttribute('routing') : null;
        if ($routing !== $currentRouting) {
            $currentRouting = $routing;
            $memo = [];
        }
        if (isset($memo[$pid])) {
            return $memo[$pid];
        }
        $typo3Version = (new Typo3Version())->getMajorVersion();
        $frontendTypoScript = $typo3Version === 13
            ? GeneralUtility::makeInstance(TypoScriptHelper::class)->getFrontendTypoScriptV13($pid)
            : TypoScriptHelper::getFrontendTypoScriptV12($pid);
        $memo[$pid] = $frontendTypoScript;
        return $frontendTypoScript;
    }
}
