<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:array="http://www.w3.org/2005/xpath-functions/array"
                xmlns:map="http://www.w3.org/2005/xpath-functions/map"
                xmlns:math="http://www.w3.org/2005/xpath-functions/math"
                xmlns:f="urn:local:functions"
                exclude-result-prefixes="#all"
                expand-text="yes"
                version="3.0">
  
  <xsl:output method="html" version="5.0" indent="no"/>
  <xsl:mode name="copyPage" on-no-match="shallow-copy"/>
  
  <!-- the source document is authoring/layout.xml: the page shell - its head, top bar and nav, which lists the pages -
       each page's content is authoring/<page>.xml, and the page is written to <page>.html in the site folder -->
  <xsl:variable name="siteDir" as="xs:string" select="resolve-uri('../', static-base-uri())"/>
  <xsl:variable name="indexTitle" as="xs:string" select="normalize-space(/html/head/title)"/>
  <!-- the site's addresses, the release the guide describes, and blog post details: shared with create-blog.xsl -->
  <xsl:include href="common.xsl"/>

  <xsl:template match="/">
    <xsl:apply-templates/>
    <xsl:call-template name="searchIndex"/>
    <xsl:call-template name="llmsTxt"/>
    <xsl:call-template name="allPages"/>
  </xsl:template>

  <!-- all-pages.html: every page in the nav, in order, after a cover and contents - for printing the whole guide, and
       for the PDF that WeasyPrint makes from it (the createVSCodePDF task, in .vscode/tasks.json). Pages share some
       ids, so each id is prefixed with its page's name and a double hyphen, and links between pages are rewritten to
       point within this page -->
  <xsl:template name="allPages">
    <xsl:variable name="navItems" as="element(li)*" select="/html/body//nav/ul/li"/>
    <xsl:variable name="pages" as="xs:string*" select="$navItems/a/@href ! substring-before(., '.html')"/>
    <xsl:variable name="guideTitle" as="xs:string" select="'XSLT and XPath for Visual Studio Code'"/>
    <xsl:result-document href="{resolve-uri('all-pages.html', $siteDir)}">
      <html lang="en">
        <head>
          <meta charset="UTF-8"/>
          <title>{$guideTitle} - User Guide</title>
          <meta name="viewport" content="width=device-width, initial-scale=1"/>
          <xsl:copy-of select="/html/head/meta[@name = ('description', 'author')]"/>
          <!-- not for search engines: it repeats every other page, which would compete with them -->
          <meta name="robots" content="noindex"/>
          <xsl:copy-of select="/html/head/link[@rel = ('stylesheet', 'icon')]"/>
          <link rel="stylesheet" href="./resources/all-pages.css"/>
        </head>
        <body class="all-pages">
          <div class="all-pages-bar">
            <a href="index.html">Back to the guide</a>
            <a href="vscode-xslt-xpath-guide.pdf">Download PDF</a>
            <button type="button" onclick="window.print()">Print or save as PDF</button>
          </div>
          <section class="cover">
            <img src="../resources/tiny-white-logo.png" alt="DeltaXignia"/>
            <h1>XSLT and XPath<br/>for Visual Studio Code</h1>
            <p class="cover-subtitle">User Guide - Release {$releaseVersion}</p>
          </section>
          <nav class="contents">
            <h2>Contents</h2>
            <ul>
              <xsl:for-each select="$navItems">
                <xsl:choose>
                  <xsl:when test="contains-token(@class, 'nav-heading')">
                    <li class="contents-group">{normalize-space(.)}</li>
                  </xsl:when>
                  <xsl:when test="a">
                    <xsl:variable name="page" as="xs:string" select="substring-before(a/@href, '.html')"/>
                    <xsl:variable name="sections" as="element()*" select="f:page-content($page)//h3"/>
                    <li class="contents-page">
                      <a href="#{$page}">{normalize-space(a)}</a>
                      <xsl:if test="exists($sections)">
                        <ul>
                          <xsl:for-each select="$sections">
                            <li><a href="#{$page}--{f:heading-id(.)}">{normalize-space(.)}</a></li>
                          </xsl:for-each>
                        </ul>
                      </xsl:if>
                    </li>
                  </xsl:when>
                </xsl:choose>
              </xsl:for-each>
            </ul>
          </nav>
          <xsl:for-each select="$navItems/a">
            <xsl:variable name="page" as="xs:string" select="substring-before(@href, '.html')"/>
            <article class="main doc-page" id="{$page}">
              <h2 class="pageTitle">{normalize-space(.)}</h2>
              <xsl:apply-templates select="f:page-content($page)/node()" mode="combined">
                <xsl:with-param name="page" as="xs:string" select="$page" tunnel="yes"/>
                <xsl:with-param name="pages" as="xs:string*" select="$pages" tunnel="yes"/>
              </xsl:apply-templates>
            </article>
          </xsl:for-each>
        </body>
      </html>
    </xsl:result-document>
  </xsl:template>

  <!-- /llms.txt, at the site's root: a summary of the guide for AI assistants and their crawlers, in the llms.txt format
       (https://llmstxt.org) - a page's link, title and description, under the nav's headings -->
  <xsl:template name="llmsTxt">
    <xsl:variable name="lines" as="xs:string*">
      <xsl:for-each-group select="/html/body//nav/ul/li" group-starting-with="li[@class eq 'nav-heading']">
        <xsl:variable name="heading" as="xs:string" select="(current-group()[@class eq 'nav-heading'] ! normalize-space(), 'Guide')[1]"/>
        <xsl:sequence select="'', '## ' || $heading, ''"/>
        <xsl:for-each select="current-group()/a">
          <xsl:variable name="mainDiv" as="element()?" select="f:page-content(substring-before(@href, '.html'))"/>
          <xsl:variable name="title" as="xs:string" select="f:page-title(normalize-space(.), string(@href), $mainDiv)"/>
          <xsl:variable name="description" as="xs:string" select="f:page-description($mainDiv, '')"/>
          <xsl:sequence select="'- [' || $title || '](' || $siteUrl || @href[. ne 'index.html'] || ')' || (': ' || $description)[$description ne '']"/>
        </xsl:for-each>
      </xsl:for-each-group>
      <!-- the blog's posts, newest first, as listed in authoring/blog/blog-layout.xml -->
      <xsl:variable name="blogLayout" as="document-node()?" select="doc(resolve-uri('authoring/blog/blog-layout.xml', $siteDir))[exists(.//nav//a)]"/>
      <xsl:if test="exists($blogLayout)">
        <xsl:sequence select="'', '## ' || $blogTitle, ''"/>
        <xsl:for-each select="$blogLayout//nav//li/a[@href ne 'index.html']">
          <xsl:variable name="post" as="document-node()" select="doc(resolve-uri('authoring/blog/' || substring-before(@href, '.html') || '.xml', $siteDir))"/>
          <xsl:sequence select="'- [' || f:post-title($post) || '](' || $blogUrl || @href || ')' || (': ' || f:post-description($post))[f:post-description($post) ne '']"/>
        </xsl:for-each>
      </xsl:if>
    </xsl:variable>
    <xsl:result-document href="{resolve-uri('../llms.txt', $siteDir)}" method="text" encoding="UTF-8">
      <xsl:text># XSLT and XPath for Visual Studio Code&#10;&#10;</xsl:text>
      <xsl:text>> DeltaXignia's free XSLT/XPath extension for Visual Studio Code: an XSLT editor, XPath editor and tester, </xsl:text>
      <xsl:text>XSpec test runner, Schematron editor, debugger and profiler, with support for XSLT 3.0, XSLT 4.0 and AI assistants. </xsl:text>
      <xsl:text>Install it from the Visual Studio Code Marketplace: https://marketplace.visualstudio.com/items?itemName=deltaxml.xslt-xpath&#10;</xsl:text>
      <xsl:text>&#10;Current release: {$releaseVersion}. The guide describes this release; the What's New page lists the changes in each release.&#10;</xsl:text>
      <xsl:text>&#10;The pages below are the extension's user guide. The whole guide is also available as one page, </xsl:text>
      <xsl:text>{$siteUrl}all-pages.html, and as a PDF, {$siteUrl}vscode-xslt-xpath-guide.pdf.&#10;</xsl:text>
      <xsl:value-of select="string-join($lines, '&#10;')"/>
      <xsl:text>&#10;</xsl:text>
    </xsl:result-document>
  </xsl:template>

  <!-- a page's content: the main div of authoring/<page>.xml -->
  <xsl:function name="f:page-content" as="element()?">
    <xsl:param name="page" as="xs:string"/>
    <xsl:sequence select="doc(resolve-uri('authoring/' || $page || '.xml', $siteDir))//div[@class eq 'main']"/>
  </xsl:function>

  <!-- a page's content in all-pages.html: ids prefixed with the page's name, and links between pages within it -->
  <xsl:mode name="combined" on-no-match="shallow-copy"/>

  <xsl:template match="h3 | h4 | h5" mode="combined">
    <xsl:param name="page" as="xs:string" tunnel="yes"/>
    <xsl:copy>
      <xsl:apply-templates select="@* except @id" mode="#current"/>
      <xsl:attribute name="id" select="$page || '--' || f:heading-id(.)"/>
      <xsl:apply-templates select="node()" mode="#current"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="@id" mode="combined">
    <xsl:param name="page" as="xs:string" tunnel="yes"/>
    <xsl:attribute name="id" select="$page || '--' || ."/>
  </xsl:template>

  <!-- a link to a section - e.g. debugger.html#xpath, or #xpath on the debugger page - goes to the section's prefixed
       id, and a link to a page - e.g. debugger.html - to #debugger; links to other sites, and to pages that aren't in
       the nav, are unchanged -->
  <xsl:template match="a/@href" mode="combined">
    <xsl:param name="page" as="xs:string" tunnel="yes"/>
    <xsl:param name="pages" as="xs:string*" tunnel="yes"/>
    <xsl:variable name="toPage" as="xs:boolean" select="matches(., '^[a-z0-9\-]+\.html(#.+)?$')"/>
    <xsl:variable name="toSection" as="xs:boolean" select="matches(., '^#.+$')"/>
    <xsl:variable name="target" as="xs:string" select="if ($toPage) then substring-before(., '.html') else $page"/>
    <xsl:variable name="fragment" as="xs:string?" select="substring-after(., '#')[. ne '']"/>
    <xsl:attribute name="href" select="
      if (($toPage or $toSection) and $target = $pages) then '#' || $target || ($fragment ! ('--' || .))
      else ."/>
  </xsl:template>

  <!-- resources/search-index.js, for search.js: an entry for each section of each page in the nav - the text before
       the first heading, and each h3, h4 and h5 with the content up to the next heading. It's a script, not JSON, so
       that it loads from file: URLs too -->
  <xsl:template name="searchIndex">
    <xsl:variable name="entries" as="map(*)*">
      <xsl:for-each select="/html/body//nav//li/a">
        <xsl:variable name="href" as="xs:string" select="string(@href)"/>
        <xsl:variable name="mainDiv" as="element()?" select="doc(resolve-uri('authoring/' || substring-before($href, '.') || '.xml', $siteDir))//div[@class eq 'main']"/>
        <xsl:variable name="column" as="element()?" select="($mainDiv/div[contains-token(@class, 'two-thirds')], $mainDiv)[1]"/>
        <xsl:variable name="page" as="xs:string" select="normalize-space(.)"/>
        <xsl:for-each-group select="f:section-flow($column/node())" group-starting-with="h3 | h4 | h5">
          <xsl:variable name="heading" as="element()?" select="current-group()[1][self::h3 | self::h4 | self::h5]"/>
          <xsl:variable name="text" as="xs:string"
                        select="normalize-space(string-join((current-group() except $heading) ! string(), ' '))"/>
          <xsl:if test="exists($heading) or $text ne ''">
            <xsl:sequence select="map {
              'page': $page,
              'section': string($heading ! normalize-space()),
              'url': $href || ($heading ! ('#' || f:heading-id(.))),
              'text': $text
            }"/>
          </xsl:if>
        </xsl:for-each-group>
      </xsl:for-each>
    </xsl:variable>
    <xsl:result-document href="{resolve-uri('resources/search-index.js', $siteDir)}" method="text" encoding="UTF-8">
      <xsl:text>// Generated by createPages.xsl - the documentation's sections, searched by search.js&#10;</xsl:text>
      <xsl:text>window.SEARCH_INDEX = </xsl:text>
      <xsl:value-of select="serialize(array { $entries }, map { 'method': 'json' })"/>
      <xsl:text>;&#10;</xsl:text>
    </xsl:result-document>
  </xsl:template>

  <!-- a column's content with the elements that only group its sections - e.g. the features page's cards - replaced by
       their contents, so that each heading is followed by the content up to the next one -->
  <xsl:function name="f:section-flow" as="node()*">
    <xsl:param name="nodes" as="node()*"/>
    <xsl:sequence select="$nodes ! (if (.//(h3 | h4 | h5)) then f:section-flow(node()) else .)"/>
  </xsl:function>

  <xsl:template match="nav//ul" mode="#default">
    <xsl:apply-templates select="li/a/@href"/>    
  </xsl:template>
  
  <xsl:template match="@href" mode="#default">
    <xsl:call-template name="makePage"/>
  </xsl:template>

  <xsl:template name="makePage">
    <xsl:variable name="filePart" as="xs:string" select="substring-before(., '.')"/>
    <xsl:variable name="outputFilename" as="xs:string" select="resolve-uri($filePart || '.html', $siteDir)"/>
    <xsl:variable name="inputFilename" as="xs:string" select="resolve-uri('authoring/' || $filePart || '.xml', $siteDir)"/>
    
    <xsl:result-document href="{$outputFilename }">
      <xsl:apply-templates select="/*" mode="copyPage">
        <xsl:with-param name="pageTitle" as="xs:string" select="./parent::a/text()" tunnel="yes"/>
        <xsl:with-param name="filePart" select="$filePart || '.html'" tunnel="yes"/>
        <xsl:with-param name="mainDiv" select="doc($inputFilename)//div[@class eq 'main']" tunnel="yes"/>
      </xsl:apply-templates>
    </xsl:result-document>
  </xsl:template>
  
  <!-- the home page (index.html) has the site's title alone -->
  <xsl:template match="title" mode="copyPage">
    <xsl:param name="pageTitle" as="xs:string" tunnel="yes"/>
    <xsl:param name="filePart" as="xs:string" tunnel="yes"/>
    <xsl:param name="mainDiv" as="element()?" tunnel="yes"/>
    <xsl:copy>
      <xsl:value-of select="f:page-title($pageTitle, $filePart, $mainDiv)"/>
    </xsl:copy>
  </xsl:template>

  <!-- the page's title, for the title element and Open Graph: its own, if authoring/<page>.xml has a <title> in its head -
       the words people search for, such as 'XSLT Testing with XSpec in VS Code', rather than the nav's 'XSpec Tests' -
       otherwise its nav label and the site's title -->
  <xsl:function name="f:page-title" as="xs:string">
    <xsl:param name="pageTitle" as="xs:string"/>
    <xsl:param name="filePart" as="xs:string"/>
    <xsl:param name="mainDiv" as="element()?"/>
    <xsl:variable name="own" as="xs:string?" select="root($mainDiv)//head/title ! normalize-space()"/>
    <xsl:sequence select="
      if ($own) then $own
      else if ($filePart eq 'index.html') then $indexTitle
      else $pageTitle || ' | ' || $indexTitle"/>
  </xsl:function>

  <!-- the page's heading: its own, if its head has an <h1>, otherwise its nav label -->
  <xsl:function name="f:page-heading" as="xs:string">
    <xsl:param name="pageTitle" as="xs:string"/>
    <xsl:param name="mainDiv" as="element()?"/>
    <xsl:sequence select="(root($mainDiv)//head/h1 ! normalize-space(), $pageTitle)[1]"/>
  </xsl:function>

  <!-- the page's own description - from its first paragraph - in place of the one in layout.xml, which every page would
       otherwise share, then its canonical URL and the Open Graph and Twitter tags that links to it are previewed with -->
  <xsl:template match="meta[@name eq 'description']" mode="copyPage">
    <xsl:param name="pageTitle" as="xs:string" tunnel="yes"/>
    <xsl:param name="filePart" as="xs:string" tunnel="yes"/>
    <xsl:param name="mainDiv" as="element()?" tunnel="yes"/>
    <xsl:variable name="description" as="xs:string" select="f:page-description($mainDiv, string(@content))"/>
    <xsl:variable name="title" as="xs:string" select="f:page-title($pageTitle, $filePart, $mainDiv)"/>
    <xsl:variable name="url" as="xs:string" select="$siteUrl || $filePart[. ne 'index.html']"/>
    <meta name="description" content="{$description}"/>
    <link rel="canonical" href="{$url}"/>
    <meta property="og:type" content="{if ($filePart eq 'index.html') then 'website' else 'article'}"/>
    <meta property="og:site_name" content="{$indexTitle}"/>
    <meta property="og:title" content="{$title}"/>
    <meta property="og:description" content="{$description}"/>
    <meta property="og:url" content="{$url}"/>
    <meta property="og:image" content="{$siteUrl}resources/og-image.png"/>
    <meta property="og:image:width" content="1200"/>
    <meta property="og:image:height" content="630"/>
    <meta property="og:image:alt" content="The XSLT debugger in Visual Studio Code, stopped at a breakpoint in a stylesheet"/>
    <meta name="twitter:card" content="summary_large_image"/>
    <script type="application/ld+json">{f:json-ld($filePart, $title, $description, $url)}</script>
  </xsl:template>

  <!-- the page's structured data, for search engines and AI assistants: the home page describes the extension as software,
       and each other page is an article that's part of the guide -->
  <xsl:function name="f:json-ld" as="xs:string">
    <xsl:param name="filePart" as="xs:string"/>
    <xsl:param name="title" as="xs:string"/>
    <xsl:param name="description" as="xs:string"/>
    <xsl:param name="url" as="xs:string"/>
    <xsl:variable name="publisher" as="map(*)" select="f:publisher()"/>
    <xsl:variable name="data" as="map(*)" select="
      if ($filePart eq 'index.html') then map {
        '@context': 'https://schema.org',
        '@type': 'SoftwareApplication',
        'name': 'XSLT/XPath for Visual Studio Code',
        'alternateName': 'XSLT Editor and XPath Editor for VS Code',
        'description': $description,
        'applicationCategory': 'DeveloperApplication',
        'applicationSubCategory': 'XSLT, XPath, XSpec and Schematron editor',
        'operatingSystem': 'Windows, macOS, Linux',
        'url': $url,
        'installUrl': 'https://marketplace.visualstudio.com/items?itemName=deltaxml.xslt-xpath',
        'softwareVersion': $releaseVersion,
        'offers': map { '@type': 'Offer', 'price': '0', 'priceCurrency': 'USD' },
        'author': $publisher,
        'publisher': $publisher
      } else map {
        '@context': 'https://schema.org',
        '@type': 'TechArticle',
        'headline': $title,
        'description': $description,
        'url': $url,
        'mainEntityOfPage': $url,
        'image': $siteUrl || 'resources/og-image.png',
        'about': map { '@type': 'SoftwareApplication', 'name': 'XSLT/XPath for Visual Studio Code', 'url': $siteUrl,
          'softwareVersion': $releaseVersion },
        'isPartOf': map { '@type': 'WebSite', 'name': $indexTitle, 'url': $siteUrl },
        'author': $publisher,
        'publisher': $publisher
      }"/>
    <xsl:sequence select="serialize($data, map { 'method': 'json', 'indent': false(), 'escape-solidus': false() })"/>
  </xsl:function>

  <!-- the description in the page's own head, if authoring/<page>.xml has one - for a page whose first paragraph
       doesn't describe it - otherwise its first paragraph: whole, if it's at most 160 characters - what search results
       show - otherwise its sentences that fit, or if the first sentence doesn't fit, the words that do; the fallback when
       there's neither is the layout's description -->
  <xsl:function name="f:page-description" as="xs:string">
    <xsl:param name="mainDiv" as="element()?"/>
    <xsl:param name="fallback" as="xs:string"/>
    <xsl:variable name="own" as="xs:string?" select="root($mainDiv)//head/meta[@name eq 'description']/@content ! normalize-space()"/>
    <xsl:variable name="column" as="element()?" select="($mainDiv/div[contains-token(@class, 'two-thirds')], $mainDiv)[1]"/>
    <xsl:variable name="text" as="xs:string" select="normalize-space(($column/p)[1])"/>
    <xsl:sequence select="
      if ($own) then $own
      else if ($text eq '') then $fallback
      else if (string-length($text) le 160) then $text
      else if (matches($text, '^.{0,159}[.!?]\s')) then replace($text, '^(.{0,159}[.!?])\s.*$', '$1')
      else replace($text, '^(.{0,156})\s.*$', '$1') || '…'"/>
  </xsl:function>
  
  <xsl:template match="div[@class eq 'main']" mode="copyPage">
    <xsl:param name="pageTitle" as="xs:string" tunnel="yes"/>
    <xsl:param name="mainDiv" as="element()" tunnel="yes"/>

    <main class="main" id="main" tabindex="-1">
      <h1 class="pageTitle">{f:page-heading($pageTitle, $mainDiv)}</h1>
      <xsl:apply-templates select="$mainDiv/node()" mode="content"/>
    </main>
  </xsl:template>

  <!-- the page's content, with an id on each heading listed in 'On this page' -->
  <xsl:mode name="content" on-no-match="shallow-copy"/>

  <xsl:template match="h3 | h4 | h5" mode="content">
    <xsl:copy>
      <xsl:apply-templates select="@*" mode="#current"/>
      <xsl:attribute name="id" select="f:heading-id(.)"/>
      <xsl:apply-templates select="node()" mode="#current"/>
    </xsl:copy>
  </xsl:template>

  <!-- a heading's own id, or one made from its text, e.g. 'Pausing on errors' gives 'pausing-on-errors' -->
  <xsl:function name="f:heading-id" as="xs:string">
    <xsl:param name="heading" as="element()"/>
    <xsl:sequence select="($heading/@id, replace(lower-case(normalize-space($heading)), '[^a-z0-9]+', '-') => replace('^-|-$', ''))[1]"/>
  </xsl:function>

  <!-- the 'On this page' column, after the main div: each h3, with the h4 and h5 headings that follow it -->
  <xsl:template match="div[@class eq 'wrapper']" mode="copyPage">
    <xsl:param name="mainDiv" as="element()" tunnel="yes"/>
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" mode="#current"/>
      <xsl:variable name="headings" as="element()*" select="$mainDiv//(h3 | h4 | h5)"/>
      <xsl:if test="count($headings[self::h3]) ge 2">
        <div class="page-toc" role="navigation" aria-label="On this page">
          <p class="page-toc-title">On this page</p>
          <ul>
            <xsl:for-each-group select="$headings" group-starting-with="h3">
              <li>
                <a href="#{f:heading-id(.)}">{normalize-space(.)}</a>
                <xsl:if test="tail(current-group())">
                  <ul>
                    <xsl:for-each select="tail(current-group())">
                      <li><a href="#{f:heading-id(.)}">{normalize-space(.)}</a></li>
                    </xsl:for-each>
                  </ul>
                </xsl:if>
              </li>
            </xsl:for-each-group>
          </ul>
        </div>
        <script src="resources/page-toc.js" defer="defer"></script>
      </xsl:if>
    </xsl:copy>
  </xsl:template>
  
  <!-- the release the guide describes, in the top bar -->
  <xsl:template match="span[@class eq 'release-version']" mode="copyPage">
    <xsl:copy>
      <xsl:copy-of select="@*"/>
      <xsl:text>Release {$releaseVersion}</xsl:text>
    </xsl:copy>
  </xsl:template>

  <!-- the current page, in the bar that shows the nav on phones: its nav heading, if it's under one, and its nav label -
       e.g. 'Editing › Invisible XML' -->
  <xsl:template match="span[@class eq 'nav-bar-label']" mode="copyPage">
    <xsl:param name="filePart" as="xs:string" tunnel="yes"/>
    <xsl:variable name="item" as="element(li)?" select="(/html/body//nav/ul/li[a/@href eq $filePart])[1]"/>
    <xsl:variable name="heading" as="element(li)?" select="$item/preceding-sibling::li[contains-token(@class, 'nav-heading')][1]"/>
    <xsl:copy>
      <xsl:copy-of select="@*"/>
      <xsl:value-of select="if ($item) then string-join(($heading, $item/a) ! normalize-space(), ' › ') else string(.)"/>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="nav//ul/li/a" mode="copyPage">
    <xsl:param name="filePart" as="xs:string" tunnel="yes"/>
    <xsl:copy>
      <xsl:apply-templates select="@* except @class" mode="#current"/>
      
      <xsl:if test="$filePart eq @href">
        <xsl:attribute name="class" select="'active'"/>
        <xsl:attribute name="aria-current" select="'page'"/>
      </xsl:if>
      <xsl:apply-templates select="node()" mode="#current"/>
    </xsl:copy>
  </xsl:template>
  
</xsl:stylesheet>