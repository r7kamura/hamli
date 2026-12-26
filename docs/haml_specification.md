# Haml specification

This specification describes how Hamli parses and renders Haml templates. The [Haml guide](haml_guide.md) introduces the language. Examples show the rendered HTML or the expected parse errors. When rendering requires extra Ruby setup, such as instance variables or helper methods, examples check the syntax tree or interpolation boundaries alone.

In syntax error examples, 👉 and 👈 surround the expected error range. Adjacent markers indicate a single position. The test removes both markers before parsing.

HTML comparisons ignore one final line feed on each side. The Ruby specs check exact line endings.

## Elements

### Tags and inline content

Haml

```haml
%div
```

Syntax tree

```text
Document
  Tag "div"
```

HTML

```html
<div></div>
```

---

Haml

```haml
%div Hello world
```

Syntax tree

```text
Document
  Tag "div"
    Text "Hello world"
```

HTML

```html
<div>Hello world</div>
```

### Nesting

Haml

```haml
%div
  %div
```

Syntax tree

```text
Document
  Tag "div"
    Tag "div"
```

HTML

```html
<div>
<div></div>
</div>
```

---

Haml

```haml
%article
  %h2 Hello
```

Syntax tree

```text
Document
  Tag "article"
    Tag "h2"
      Text "Hello"
```

HTML

```html
<article>
<h2>Hello</h2>
</article>
```

---

Haml

```haml
%article
  %h2= title
  %p= summary
%footer Read more
```

Local variables

```json
{"title":"Release notes","summary":"Two new filters"}
```

Syntax tree

```text
Document
  Tag "article"
    Tag "h2"
      Output "= title"
    Tag "p"
      Output "= summary"
  Tag "footer"
    Text "Read more"
```

HTML

```html
<article>
<h2>Release notes</h2>
<p>Two new filters</p>
</article>
<footer>Read more</footer>
```

### Indentation width

One level can be any number of spaces, as long as every level uses the same width.

Haml

```haml
%section
 %p
  note
```

Syntax tree

```text
Document
  Tag "section"
    Tag "p"
      Text "note"
```

HTML

```html
<section>
<p>
note
</p>
</section>
```

---

Haml

```haml
%section
   %p
      note
```

Syntax tree

```text
Document
  Tag "section"
    Tag "p"
      Text "note"
```

HTML

```html
<section>
<p>
note
</p>
</section>
```

### Void elements

Haml

```haml
%br
```

Syntax tree

```text
Document
  Tag "br"
```

HTML

```html
<br>
```

---

Haml

```haml
%br/
```

Syntax tree

```text
Document
  Tag "br"
```

HTML

```html
<br>
```

---

Haml

```haml
%img(src="/logo.png" alt="Logo")
```

Syntax tree

```text
Document
  Tag "img"
    HtmlAttributes "(src=\"/logo.png\" alt=\"Logo\")"
      HtmlAttribute "src"
        String "\"/logo.png\""
      HtmlAttribute "alt"
        String "\"Logo\""
```

HTML

```html
<img alt="Logo" src="/logo.png">
```

---

Haml

```haml
%widget
```

Options

```json
{"autoclose":["widget"]}
```

Syntax tree

```text
Document
  Tag "widget"
```

HTML

```html
<widget>
```

---

Haml

```haml
%gadget
```

Options

```json
{"autoclose":["widget"]}
```

Syntax tree

```text
Document
  Tag "gadget"
```

HTML

```html
<gadget></gadget>
```

### Tag names

Haml

```haml
%turbo-frame#notifications
```

Syntax tree

```text
Document
  Tag "turbo-frame"
    Id "#notifications"
```

HTML

```html
<turbo-frame id="notifications"></turbo-frame>
```

---

Haml

```haml
%svg:path
```

Syntax tree

```text
Document
  Tag "svg:path"
```

HTML

```html
<svg:path></svg:path>
```

---

Haml

```haml
%linearGradient
```

Syntax tree

```text
Document
  Tag "linearGradient"
```

HTML

```html
<linearGradient></linearGradient>
```

---

Haml

```haml
%-_ note
```

Syntax tree

```text
Document
  Tag "-_"
    Text "note"
```

HTML

```html
<-_>note</-_>
```

---

Haml

```haml
%span- note
```

Syntax tree

```text
Document
  Tag "span-"
    Text "note"
```

HTML

```html
<span->note</span->
```

---

Haml

```haml
%h1 Title
```

Syntax tree

```text
Document
  Tag "h1"
    Text "Title"
```

HTML

```html
<h1>Title</h1>
```

### Doctype

Haml

```haml
!!!
```

Syntax tree

```text
Document
  Doctype "!!!"
```

HTML

```html
<!DOCTYPE html>
```

---

Haml

```haml
!!! 5
```

Syntax tree

```text
Document
  Doctype "!!! 5"
```

HTML

```html
<!DOCTYPE html>
```

---

Haml

```haml
!!! Strict
```

Syntax tree

```text
Document
  Doctype "!!! Strict"
```

HTML

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01//EN" "http://www.w3.org/TR/html4/strict.dtd">
```

---

Haml

```haml
!!! Frameset
```

Syntax tree

```text
Document
  Doctype "!!! Frameset"
```

HTML

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Frameset//EN" "http://www.w3.org/TR/html4/frameset.dtd">
```

---

Haml

```haml
!!! Transitional
```

Syntax tree

```text
Document
  Doctype "!!! Transitional"
```

HTML

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">
```

## Text and comments

### Plain text

Haml

```haml
Hello
```

Syntax tree

```text
Document
  Text "Hello"
```

HTML

```html
Hello
```

---

Haml

```haml
%p /docs
```

Syntax tree

```text
Document
  Tag "p"
    Text "/docs"
```

HTML

```html
<p>/docs</p>
```

### Escaping the first character

Haml

```haml
\%article
```

Syntax tree

```text
Document
  Text "%article"
```

HTML

```html
%article
```

---

Haml

```haml
\= total
```

Syntax tree

```text
Document
  Text "= total"
```

HTML

```html
= total
```

---

Haml

```haml
\- Draft
```

Syntax tree

```text
Document
  Text "- Draft"
```

HTML

```html
- Draft
```

### HTML comments

Haml

```haml
/ Main navigation
```

Syntax tree

```text
Document
  HtmlComment "/ Main navigation"
```

HTML

```html
<!-- Main navigation -->
```

---

Haml

```haml
/
  %div Preview
```

Syntax tree

```text
Document
  HtmlComment "/"
    Tag "div"
      Text "Preview"
```

HTML

```html
<!--
<div>Preview</div>
-->
```

---

Haml

```haml
/[if IE]
  %div Legacy browser
```

Syntax tree

```text
Document
  HtmlComment "/[if IE]"
    Tag "div"
      Text "Legacy browser"
```

HTML

```html
<!--[if IE]>
<div>Legacy browser</div>
<![endif]-->
```

---

Haml

```haml
/
  = build
```

Local variables

```json
{"build":"Build 42"}
```

Syntax tree

```text
Document
  HtmlComment "/"
    Output "= build"
```

HTML

```html
<!--
Build 42
-->
```

---

Haml

```haml
/
  \
```

Syntax tree

```text
Document
  HtmlComment "/"
    Text ""
```

HTML

```html
<!--

-->
```

---

A backslash keeps the spaces after it, so the comment text can start deeper than the indentation.

Haml

```haml
/
  \       note
/
  note
```

Syntax tree

```text
Document
  HtmlComment "/"
    Text "       note"
  HtmlComment "/"
    Text "note"
```

HTML

```html
<!--
       note
-->
<!--
note
-->
```

### Haml comments

Haml

```haml
-# Internal note
```

Syntax tree

```text
Document
  HamlComment "-# Internal note"
```

HTML

```html
```

---

Haml

```haml
%div
  -# Hidden note
```

Syntax tree

```text
Document
  Tag "div"
    HamlComment "-# Hidden note"
```

HTML

```html
<div>
</div>
```

---

Haml

```haml
-#
  Draft
    Not published
```

Syntax tree

```text
Document
  HamlComment "-#\n  Draft\n    Not published"
```

HTML

```html
```

## Classes and IDs

Haml

```haml
%article.post#featured Latest release
```

Syntax tree

```text
Document
  Tag "article"
    Class ".post"
    Id "#featured"
    Text "Latest release"
```

HTML

```html
<article class="post" id="featured">Latest release</article>
```

### Class and ID shortcuts

Haml

```haml
.card
```

Syntax tree

```text
Document
  Tag "div"
    Class ".card"
```

HTML

```html
<div class="card"></div>
```

---

Haml

```haml
#navigation
```

Syntax tree

```text
Document
  Tag "div"
    Id "#navigation"
```

HTML

```html
<div id="navigation"></div>
```

---

Haml

```haml
.notice Hello
```

Syntax tree

```text
Document
  Tag "div"
    Class ".notice"
    Text "Hello"
```

HTML

```html
<div class="notice">Hello</div>
```

---

Haml

```haml
.card#featured
```

Syntax tree

```text
Document
  Tag "div"
    Class ".card"
    Id "#featured"
```

HTML

```html
<div class="card" id="featured"></div>
```

### Combining shortcuts

Haml

```haml
%article.card.featured
```

Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    Class ".featured"
```

HTML

```html
<article class="card featured"></article>
```

---

Haml

```haml
%article#main.card.featured
```

Syntax tree

```text
Document
  Tag "article"
    Id "#main"
    Class ".card"
    Class ".featured"
```

HTML

```html
<article class="card featured" id="main"></article>
```

---

Haml

```haml
%article.card.featured#main
```

Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    Class ".featured"
    Id "#main"
```

HTML

```html
<article class="card featured" id="main"></article>
```

### Repeated shortcuts

Haml

```haml
%article#draft#published
```

Syntax tree

```text
Document
  Tag "article"
    Id "#draft"
    Id "#published"
```

HTML

```html
<article id="published"></article>
```

---

Haml

```haml
%article.card.card
```

Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    Class ".card"
```

HTML

```html
<article class="card card"></article>
```

## Attributes

### HTML-style attributes

Haml

```haml
%a(href="/docs")
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

HTML

```html
<a href="/docs"></a>
```

---

Haml

```haml
%a(href="/docs")
```

Options

```json
{"attr_quote":"'"}
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

HTML

```html
<a href='/docs'></a>
```

---

Haml

```haml
%a#top.nav{href: "/docs", data: {section: "guide"}, hidden: true}
```

Options

```json
{"attr_quote":"*"}
```

Syntax tree

```text
Document
  Tag "a"
    Id "#top"
    Class ".nav"
    HashAttributes "{href: \"/docs\", data: {section: \"guide\"}, hidden: true}"
```

HTML

```html
<a class=*nav* data-section=*guide* hidden href=*/docs* id=*top*></a>
```

---

Haml

```haml
%a(href=url)
```

Local variables

```json
{"url":"/docs"}
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url)"
      HtmlAttribute "href"
        RubyExpression "url"
```

HTML

```html
<a href="/docs"></a>
```

---

Haml

```haml
%a(href=url title=label)
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

HTML

```html
<a href="/docs" title="Documentation"></a>
```

---

Haml

```haml
%a(href=url
   title=label)
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url\n   title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

HTML

```html
<a href="/docs" title="Documentation"></a>
```

### Ruby hashes

Haml

```haml
%a{ :href => url }
```

Local variables

```json
{"url":"/docs"}
```

Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{ :href => url }"
```

HTML

```html
<a href="/docs"></a>
```

---

Haml

```haml
%a{ :href => url,
    :title => label }
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{ :href => url,\n    :title => label }"
```

HTML

```html
<a href="/docs" title="Documentation"></a>
```

---

Haml

```haml
%a(href="/help"){title: "Read the guide"} Help
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/help\")"
      HtmlAttribute "href"
        String "\"/help\""
    HashAttributes "{title: \"Read the guide\"}"
    Text "Help"
```

HTML

```html
<a href="/help" title="Read the guide">Help</a>
```

---

Haml

```haml
%a{href: "/posts?page=#{page}"} Page #{page}
```

Local variables

```json
{"page":2}
```

Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{href: \"/posts?page=\#{page}\"}"
    InterpolatedText "Page \#{page}"
      Interpolation "\#{page}"
```

HTML

```html
<a href="/posts?page=2">Page 2</a>
```

---

Haml

```haml
%div{title: '<x>'}
```

Options

```json
{"escape_attrs":false}
```

Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{title: '<x>'}"
```

HTML

```html
<div title="<x>"></div>
```

---

Haml

```haml
%section{props, lang: "en"}
```

Local variables

```json
{"props":{"title":"Guide"}}
```

Syntax tree

```text
Document
  Tag "section"
    HashAttributes "{props, lang: \"en\"}"
```

HTML

```html
<section lang="en" title="Guide"></section>
```

---

Haml

```haml
%section{key => "Guide"}
```

Local variables

```json
{"key":"title"}
```

Syntax tree

```text
Document
  Tag "section"
    HashAttributes "{key => \"Guide\"}"
```

HTML

```html
<section title="Guide"></section>
```

---

Haml

```haml
%section{"ti#{part}" => "Guide"}
```

Local variables

```json
{"part":"tle"}
```

Syntax tree

```text
Document
  Tag "section"
    HashAttributes "{\"ti\#{part}\" => \"Guide\"}"
```

HTML

```html
<section title="Guide"></section>
```

---

Haml

```haml
%section{**props}
```

Local variables

```json
{"props":{"title":"Guide","lang":"en"}}
```

Syntax tree

```text
Document
  Tag "section"
    HashAttributes "{**props}"
```

HTML

```html
<section lang="en" title="Guide"></section>
```

### Punctuation in attribute names

Haml

```haml
%p(#foo=name)
```

Local variables

```json
{"name":"<&"}
```

Syntax tree

```text
Document
  Tag "p"
    HtmlAttributes "(#foo=name)"
      HtmlAttribute "#foo"
        RubyExpression "name"
```

HTML

```html
<p #foo="&lt;&amp;"></p>
```

---

Haml

```haml
%div(@click.stop="}")
```

Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(@click.stop=\"}\")"
      HtmlAttribute "@click.stop"
        String "\"}\""
```

HTML

```html
<div @click.stop="}"></div>
```

### Overlapping attribute names

Haml

```haml
%a{'aria-a': 2, aria: {a: 1}}
```

Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{'aria-a': 2, aria: {a: 1}}"
```

HTML

```html
<a aria-a="1" aria-a="2"></a>
```

### Local variables in attributes

Haml

```haml
- _hamli_attribute_0 = 'en'
%a{title: name, lang: _hamli_attribute_0}
= _hamli_attribute_0
```

Local variables

```json
{"name":"x"}
```

Syntax tree

```text
Document
  Control "- _hamli_attribute_0 = 'en'"
  Tag "a"
    HashAttributes "{title: name, lang: _hamli_attribute_0}"
  Output "= _hamli_attribute_0"
```

HTML

```html
<a lang="en" title="x"></a>
en
```

## Attribute values

### Boolean attributes

Haml

```haml
%div(custom)
```

Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(custom)"
      HtmlAttribute "custom"
```

HTML

```html
<div custom="true"></div>
```

---

Haml

```haml
%button(disabled)
```

Syntax tree

```text
Document
  Tag "button"
    HtmlAttributes "(disabled)"
      HtmlAttribute "disabled"
```

HTML

```html
<button disabled></button>
```

---

Haml

```haml
%input(checked=selected)
```

Local variables

```json
{"selected":true}
```

Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(checked=selected)"
      HtmlAttribute "checked"
        RubyExpression "selected"
```

HTML

```html
<input checked>
```

---

Haml

```haml
%input(type="checkbox" checked=true)
```

Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(type=\"checkbox\" checked=true)"
      HtmlAttribute "type"
        String "\"checkbox\""
      HtmlAttribute "checked"
        RubyExpression "true"
```

HTML

```html
<input checked type="checkbox">
```

---

Haml

```haml
%input(type="checkbox" checked=false)
```

Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(type=\"checkbox\" checked=false)"
      HtmlAttribute "type"
        String "\"checkbox\""
      HtmlAttribute "checked"
        RubyExpression "false"
```

HTML

```html
<input type="checkbox">
```

---

Haml

```haml
%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
```

Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}"
```

HTML

```html
<div custom="false" nomodule="false"></div>
```

---

Haml

```haml
%button{aria: {expanded: "false"}} Details
```

Syntax tree

```text
Document
  Tag "button"
    HashAttributes "{aria: {expanded: \"false\"}}"
    Text "Details"
```

HTML

```html
<button aria-expanded="false">Details</button>
```

### Data and ARIA attributes

Haml

```haml
%div{ :data => { key => value } }
```

Local variables

```json
{"key":"theme","value":"dark"}
```

Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ :data => { key => value } }"
```

HTML

```html
<div data-theme="dark"></div>
```

---

Haml

```haml
%button{data: {dialog: {target: "help"}}} Help
```

Syntax tree

```text
Document
  Tag "button"
    HashAttributes "{data: {dialog: {target: \"help\"}}}"
    Text "Help"
```

HTML

```html
<button data-dialog-target="help">Help</button>
```

---

Haml

```haml
%button{aria: {expanded: false}, data: {loading: false}} Details
```

Syntax tree

```text
Document
  Tag "button"
    HashAttributes "{aria: {expanded: false}, data: {loading: false}}"
    Text "Details"
```

HTML

```html
<button>Details</button>
```

---

Haml

```haml
%p{id: 'k', data: {a: value, a_b: 1}}
```

Local variables

```json
{"value":"x"}
```

Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{id: 'k', data: {a: value, a_b: 1}}"
```

HTML

```html
<p data-a="x" data-a-b="1" id="k"></p>
```

---

A `data` or `aria` hash that contains itself is rendered without following the self-reference.

Haml

```haml
- data = { a: { b: 'c' } }
- data[:d] = data
%div{ data: data }
```

Syntax tree

```text
Document
  Control "- data = { a: { b: 'c' } }"
  Control "- data[:d] = data"
  Tag "div"
    HashAttributes "{ data: data }"
```

HTML

```html
<div data-a-b="c"></div>
```

---

Haml

```haml
- aria = { label: 'hi' }
- aria[:describedby] = aria
%div{ aria: aria }
```

Syntax tree

```text
Document
  Control "- aria = { label: 'hi' }"
  Control "- aria[:describedby] = aria"
  Tag "div"
    HashAttributes "{ aria: aria }"
```

HTML

```html
<div aria-label="hi"></div>
```

## Attribute merging and object references

Haml

```haml
%li.item{class: [current && "active"]}= label
```

Local variables

```json
{"current":true,"label":"Profile"}
```

Syntax tree

```text
Document
  Tag "li"
    Class ".item"
    HashAttributes "{class: [current && \"active\"]}"
    Output "= label"
```

HTML

```html
<li class="item active">Profile</li>
```

---

Haml

```haml
%li.item{class: [current && "active"]}= label
```

Local variables

```json
{"current":false,"label":"Profile"}
```

Syntax tree

```text
Document
  Tag "li"
    Class ".item"
    HashAttributes "{class: [current && \"active\"]}"
    Output "= label"
```

HTML

```html
<li class="item">Profile</li>
```

### Combining shortcuts with attributes

Haml

```haml
%article.card(class="featured")
```

Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    HtmlAttributes "(class=\"featured\")"
      HtmlAttribute "class"
        String "\"featured\""
```

HTML

```html
<article class="card featured"></article>
```

---

Haml

```haml
%article#post{id: 42}
```

Syntax tree

```text
Document
  Tag "article"
    Id "#post"
    HashAttributes "{id: 42}"
```

HTML

```html
<article id="post_42"></article>
```

---

Haml

```haml
.card{class: ['featured', 'new']}(class="pinned")
```

Syntax tree

```text
Document
  Tag "div"
    Class ".card"
    HashAttributes "{class: ['featured', 'new']}"
    HtmlAttributes "(class=\"pinned\")"
      HtmlAttribute "class"
        String "\"pinned\""
```

HTML

```html
<div class="card pinned featured new"></div>
```

### Arrays and conditional values

Haml

```haml
%article{class: ["card", featured && "featured"]}
```

Local variables

```json
{"featured":false}
```

Syntax tree

```text
Document
  Tag "article"
    HashAttributes "{class: [\"card\", featured && \"featured\"]}"
```

HTML

```html
<article class="card"></article>
```

---

Haml

```haml
%article{id: ["post", number]}
```

Local variables

```json
{"number":42}
```

Syntax tree

```text
Document
  Tag "article"
    HashAttributes "{id: [\"post\", number]}"
```

HTML

```html
<article id="post_42"></article>
```

---

Haml

```haml
%p{class: false, id: nil}
```

Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{class: false, id: nil}"
```

HTML

```html
<p class="" id=""></p>
```

---

Haml

```haml
.box{props}
```

Local variables

```json
{"props":{"class":["box","large"]}}
```

Syntax tree

```text
Document
  Tag "div"
    Class ".box"
    HashAttributes "{props}"
```

HTML

```html
<div class="box large"></div>
```

---

Haml

```haml
#main.box{id: [], class: []}
```

Syntax tree

```text
Document
  Tag "div"
    Id "#main"
    Class ".box"
    HashAttributes "{id: [], class: []}"
```

HTML

```html
<div class="box" id="main"></div>
```

---

Haml

```haml
%p{id: [nil, false], class: [nil, false], title: []}
```

Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{id: [nil, false], class: [nil, false], title: []}"
```

HTML

```html
<p class="" id="" title="[]"></p>
```

---

Haml

```haml
%p{title: false, lang: nil}
```

Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{title: false, lang: nil}"
```

HTML

```html
<p lang="" title="false"></p>
```

### Object references

Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user]
```

Syntax tree

```text
Document
  Control "- user = Struct.new(:haml_object_ref, :id).new('user', 42)"
  Tag "div"
    ObjectReference "[user]"
```

HTML

```html
<div class="user" id="user_42"></div>
```

---

Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user, :author]
```

Syntax tree

```text
Document
  Control "- user = Struct.new(:haml_object_ref, :id).new('user', 42)"
  Tag "div"
    ObjectReference "[user, :author]"
```

HTML

```html
<div class="author_user" id="author_user_42"></div>
```

### Record keys

For a record with a composite key, Hamli joins the parts with underscores. This stand-in exposes both methods. Hamli follows the [Haml reference](https://haml.info/docs/yardoc/file.REFERENCE.html#object-reference-) here. Haml 7.5.2 uses `id` directly and renders `post_99` instead.

Haml

```haml
- post = Struct.new(:haml_object_ref, :id, :to_key).new('post', 99, [3, 7])
%article[post]
```

Syntax tree

```text
Document
  Control "- post = Struct.new(:haml_object_ref, :id, :to_key).new('post', 99, [3, 7])"
  Tag "article"
    ObjectReference "[post]"
```

HTML

```html
<article class="post" id="post_3_7"></article>
```

## Ruby output and interpolation

### Printing a Ruby expression

Haml

```haml
= greeting
```

Local variables

```json
{"greeting":"Hello"}
```

Syntax tree

```text
Document
  Output "= greeting"
```

HTML

```html
Hello
```

---

Haml

```haml
%div= title
```

Local variables

```json
{"title":"News & events"}
```

Syntax tree

```text
Document
  Tag "div"
    Output "= title"
```

HTML

```html
<div>News &amp; events</div>
```

---

Haml

```haml
%p = total
```

Syntax tree

```text
Document
  Tag "p"
    Text "= total"
```

HTML

```html
<p>= total</p>
```

### HTML escaping

Haml

```haml
%p= greeting
```

Local variables

```json
{"greeting":"A & B"}
```

Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

HTML

```html
<p>A &amp; B</p>
```

---

Haml

```haml
&= title
```

Local variables

```json
{"title":"Books & games"}
```

Syntax tree

```text
Document
  Output "&= title"
```

HTML

```html
Books &amp; games
```

---

Haml

```haml
!= title
```

Local variables

```json
{"title":"Books & games"}
```

Syntax tree

```text
Document
  Output "!= title"
```

HTML

```html
Books & games
```

---

Haml

```haml
%p&= title
```

Local variables

```json
{"title":"News & events"}
```

Syntax tree

```text
Document
  Tag "p"
    Output "&= title"
```

HTML

```html
<p>News &amp; events</p>
```

---

Haml

```haml
%p!= title
```

Local variables

```json
{"title":"News & events"}
```

Syntax tree

```text
Document
  Tag "p"
    Output "!= title"
```

HTML

```html
<p>News & events</p>
```

---

Haml

```haml
= "'>\""
```

Syntax tree

```text
Document
  Output "= \"'>\\\"\""
```

HTML

```html
&#39;&gt;&quot;
```

---

Haml

```haml
%h1= title
```

Local variables

```json
{"title":"A <draft> & notes"}
```

Syntax tree

```text
Document
  Tag "h1"
    Output "= title"
```

HTML

```html
<h1>A &lt;draft&gt; &amp; notes</h1>
```

### Interpolating text

Haml

```haml
== Hello
```

Syntax tree

```text
Document
  Text "Hello"
```

HTML

```html
Hello
```

---

Haml

```haml
%p== Hello
```

Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
```

HTML

```html
<p>Hello</p>
```

---

Haml

```haml
%p Hello #{name}
```

Local variables

```json
{"name":"<Ruby>"}
```

Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "Hello \#{name}"
      Interpolation "\#{name}"
```

HTML

```html
<p>Hello &lt;Ruby&gt;</p>
```

---

Haml

```haml
#{greeting} Ruby
```

Local variables

```json
{"greeting":"Hello"}
```

Syntax tree

```text
Document
  InterpolatedText "\#{greeting} Ruby"
    Interpolation "\#{greeting}"
```

HTML

```html
Hello Ruby
```

---

Haml

```haml
%p #{name} has #{count} messages.
```

Local variables

```json
{"name":"Ada","count":3}
```

Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "\#{name} has \#{count} messages."
      Interpolation "\#{name}"
      Interpolation "\#{count}"
```

HTML

```html
<p>Ada has 3 messages.</p>
```

### Literal interpolation markers

Haml

```haml
%p Hello \#{name}
```

Local variables

```json
{"name":"Ada"}
```

Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "Hello \\\#{name}"
```

HTML

```html
<p>Hello #{name}</p>
```

---

Haml

```haml
\#{greeting}
```

Local variables

```json
{"greeting":"Hello"}
```

Syntax tree

```text
Document
  InterpolatedText "\#{greeting}"
    Interpolation "\#{greeting}"
```

HTML

```html
Hello
```

### Interpolation in attributes

Haml

```haml
%p(title="Hi #{name}")
```

Local variables

```json
{"name":"<&"}
```

Syntax tree

```text
Document
  Tag "p"
    HtmlAttributes "(title=\"Hi \#{name}\")"
      HtmlAttribute "title"
        InterpolatedString "\"Hi \#{name}\""
          Interpolation "\#{name}"
```

HTML

```html
<p title="Hi &lt;&amp;"></p>
```

---

Haml

```haml
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

Local variables

```json
{"name":"Alice"}
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(title='Hi \#{name}')"
      HtmlAttribute "title"
        InterpolatedString "'Hi \#{name}'"
          Interpolation "\#{name}"
    HashAttributes "{alt: 'Hi \#{name}'}"
```

HTML

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

---

Haml

```haml
%a(title='あ "Hi" it\'s \#{name} \\#{name} &')
```

Local variables

```json
{"name":"<"}
```

Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(title='あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &')"
      HtmlAttribute "title"
        InterpolatedString "'あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &'"
          Interpolation "\#{name}"
```

HTML

```html
<a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
```

## Control flow

### Running Ruby without output

Haml

```haml
- greeting
```

Local variables

```json
{"greeting":"Hello"}
```

Syntax tree

```text
Document
  Control "- greeting"
```

HTML

```html
```

### Choosing a branch

Haml

```haml
- if score >= 90
  Excellent
- elsif score >= 60
  Pass
- else
  Try again
```

Local variables

```json
{"score":75}
```

Syntax tree

```text
Document
  Control "- if score >= 90"
    Text "Excellent"
  Control "- elsif score >= 60"
    Text "Pass"
  Control "- else"
    Text "Try again"
```

HTML

```html
Pass
```

---

Haml

```haml
- unless signed_in
  %a(href="/login") Sign in
```

Local variables

```json
{"signed_in":false}
```

Syntax tree

```text
Document
  Control "- unless signed_in"
    Tag "a"
      HtmlAttributes "(href=\"/login\")"
        HtmlAttribute "href"
          String "\"/login\""
      Text "Sign in"
```

HTML

```html
<a href="/login">Sign in</a>
```

---

Haml

```haml
- case status
- when 'draft'
  Draft
- when 'published'
  Live
- else
  Unknown
```

Local variables

```json
{"status":"published"}
```

Syntax tree

```text
Document
  Control "- case status"
  Control "- when 'draft'"
    Text "Draft"
  Control "- when 'published'"
    Text "Live"
  Control "- else"
    Text "Unknown"
```

HTML

```html
Live
```

---

Haml

```haml
- case [1, 2]
- in [1, x]
  %p= x
- else
  %p no
```

Syntax tree

```text
Document
  Control "- case [1, 2]"
  Control "- in [1, x]"
    Tag "p"
      Output "= x"
  Control "- else"
    Tag "p"
      Text "no"
```

HTML

```html
<p>2</p>
```

### Iteration

Haml

```haml
%ul
  - fruits.each do |fruit|
    %li= fruit
```

Local variables

```json
{"fruits":["Apple","Pear"]}
```

Syntax tree

```text
Document
  Tag "ul"
    Control "- fruits.each do |fruit|"
      Tag "li"
        Output "= fruit"
```

HTML

```html
<ul>
<li>Apple</li>
<li>Pear</li>
</ul>
```

---

Haml

```haml
%ul
  - items.each do |item|
    %li.row{title: item}= item
```

Local variables

```json
{"items":["<&"]}
```

Syntax tree

```text
Document
  Tag "ul"
    Control "- items.each do |item|"
      Tag "li"
        Class ".row"
        HashAttributes "{title: item}"
        Output "= item"
```

HTML

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

---

Haml

```haml
- if posts.empty?
  %p No posts yet.
- else
  %ul
    - posts.each do |post|
      %li= post
```

Local variables

```json
{"posts":[]}
```

Syntax tree

```text
Document
  Control "- if posts.empty?"
    Tag "p"
      Text "No posts yet."
  Control "- else"
    Tag "ul"
      Control "- posts.each do |post|"
        Tag "li"
          Output "= post"
```

HTML

```html
<p>No posts yet.</p>
```

### Empty branches

Haml

```haml
- if false
  a
- else
b
```

Syntax tree

```text
Document
  Control "- if false"
    Text "a"
  Control "- else"
  Text "b"
```

HTML

```html
b
```

### Returning a block value

Haml

```haml
= 1.times do
  - raise 'error'
- rescue
  recovered
- ensure
  done
%p after
```

Syntax tree

```text
Document
  Output "= 1.times do"
    Control "- raise 'error'"
  Control "- rescue"
    Text "recovered"
  Control "- ensure"
    Text "done"
  Tag "p"
    Text "after"
```

HTML

```html
1<p>after</p>
```

## Whitespace

### Whitespace around an element

Haml

```haml
%span Hello
%strong Ruby
%span !
```

Syntax tree

```text
Document
  Tag "span"
    Text "Hello"
  Tag "strong"
    Text "Ruby"
  Tag "span"
    Text "!"
```

HTML

```html
<span>Hello</span>
<strong>Ruby</strong>
<span>!</span>
```

---

Haml

```haml
%span Hello
%strong> Ruby
%span !
```

Syntax tree

```text
Document
  Tag "span"
    Text "Hello"
  Tag "strong"
    Text "Ruby"
  Tag "span"
    Text "!"
```

HTML

```html
<span>Hello</span><strong>Ruby</strong><span>!</span>
```

---

Haml

```haml
Read (
%a(href="/docs")> the guide
).
```

Syntax tree

```text
Document
  Text "Read ("
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
    Text "the guide"
  Text ")."
```

HTML

```html
Read (<a href="/docs">the guide</a>).
```

---

Haml

```haml
%div
  %p Hello
  %p World
```

Options

```json
{"remove_whitespace":true}
```

Syntax tree

```text
Document
  Tag "div"
    Tag "p"
      Text "Hello"
    Tag "p"
      Text "World"
```

HTML

```html
<div><p>Hello</p><p>World</p></div>
```

### Whitespace inside an element

Haml

```haml
%p
  Hello
  Ruby
```

Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
    Text "Ruby"
```

HTML

```html
<p>
Hello
Ruby
</p>
```

---

Haml

```haml
%p<
  Hello
  Ruby
```

Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
    Text "Ruby"
```

HTML

```html
<p>Hello
Ruby</p>
```

---

Haml

```haml
%p<>
  = greeting
```

Local variables

```json
{"greeting":"Hello"}
```

Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

HTML

```html
<p>Hello</p>
```

---

Haml

```haml
%div<
  hello
  #{name}!
  world
```

Local variables

```json
{"name":"Ruby"}
```

Syntax tree

```text
Document
  Tag "div"
    Text "hello"
    InterpolatedText "\#{name}!"
      Interpolation "\#{name}"
    Text "world"
```

HTML

```html
<div>hello
Ruby!world</div>
```

### Preserving line breaks

Haml

```haml
~ snippet
```

Local variables

```json
{"snippet":"<pre>first\nsecond</pre>"}
```

Syntax tree

```text
Document
  Output "~ snippet"
```

HTML

```html
&lt;pre&gt;first
second&lt;/pre&gt;
```

---

Haml

```haml
%code
  a
  b
```

Syntax tree

```text
Document
  Tag "code"
    Text "a"
    Text "b"
```

HTML

```html
<code>a
b</code>
```

---

Haml

```haml
= snippet
```

Local variables

```json
{"snippet":"<pre>first\nsecond</pre>"}
```

Options

```json
{"escape_html":false}
```

Syntax tree

```text
Document
  Output "= snippet"
```

HTML

```html
<pre>first
second</pre>
```

---

Haml

```haml
~ snippet
```

Local variables

```json
{"snippet":"<pre>first\nsecond</pre>"}
```

Options

```json
{"escape_html":false}
```

Syntax tree

```text
Document
  Output "~ snippet"
```

HTML

```html
<pre>first&#x000A;second</pre>
```

### Whitespace at branch boundaries

Haml

```haml
- if true
  a
- else
  b
%br>
c
```

Syntax tree

```text
Document
  Control "- if true"
    Text "a"
  Control "- else"
    Text "b"
  Tag "br"
  Text "c"
```

HTML

```html
a<br>c
```

---

Haml

```haml
- if true
  A
- else
  %b> B
```

Syntax tree

```text
Document
  Control "- if true"
    Text "A"
  Control "- else"
    Tag "b"
      Text "B"
```

HTML

```html
A
```

---

Haml

```haml
%span<
  - if false
    A
  - else
    B
  C
```

Syntax tree

```text
Document
  Tag "span"
    Control "- if false"
      Text "A"
    Control "- else"
      Text "B"
    Text "C"
```

HTML

```html
<span>BC</span>
```

### Preformatted content

Haml

```haml
%pre
  first line
  second line
```

Syntax tree

```text
Document
  Tag "pre"
    Text "first line"
    Text "second line"
```

HTML

```html
<pre>first line
second line</pre>
```

---

Haml

```haml
%textarea
  first line
  second line
```

Syntax tree

```text
Document
  Tag "textarea"
    Text "first line"
    Text "second line"
```

HTML

```html
<textarea>first line
second line</textarea>
```

---

Haml

```haml
%pre
  A
  - if true
    B
  C
```

Syntax tree

```text
Document
  Tag "pre"
    Text "A"
    Control "- if true"
      Text "B"
    Text "C"
```

HTML

```html
<pre>A
BC</pre>
```

---

Haml

```haml
%textarea
  - if true
    B
  - else
    -# empty
  C
```

Syntax tree

```text
Document
  Tag "textarea"
    Control "- if true"
      Text "B"
    Control "- else"
      HamlComment "-# empty"
    Text "C"
```

HTML

```html
<textarea>B
C</textarea>
```

---

Haml

```haml
%pre
  - if true
    - if true
      B
    - else
      D
  - else
    E
  C
```

Syntax tree

```text
Document
  Tag "pre"
    Control "- if true"
      Control "- if true"
        Text "B"
      Control "- else"
        Text "D"
    Control "- else"
      Text "E"
    Text "C"
```

HTML

```html
<pre>B
C</pre>
```

### Repeated content

Haml

```haml
%pre
  - 2.times do
    %i B
  C
```

Syntax tree

```text
Document
  Tag "pre"
    Control "- 2.times do"
      Tag "i"
        Text "B"
    Text "C"
```

HTML

```html
<pre><i>B</i><i>B</i>C</pre>
```

---

Haml

```haml
%pre
  A
  - 0.times do
    B
  C
```

Syntax tree

```text
Document
  Tag "pre"
    Text "A"
    Control "- 0.times do"
      Text "B"
    Text "C"
```

HTML

```html
<pre>A
C</pre>
```

## Multiline expressions

### Joining lines with a pipe

Haml

```haml
%p a |
  b |
```

Syntax tree

```text
Document
  Tag "p"
    Text "a |\n  b |"
```

HTML

```html
<p>a b</p>
```

---

Haml

```haml
- total = subtotal + |
  tax |
= total
```

Local variables

```json
{"subtotal":10,"tax":2}
```

Syntax tree

```text
Document
  Control "- total = subtotal + tax"
  Output "= total"
```

HTML

```html
12
```

---

Haml

```haml
= 'a' +  |
  'b' + |
  'c' |
'd'
```

Syntax tree

```text
Document
  Output "= 'a' +  'b' + 'c'"
  Text "'d'"
```

HTML

```html
abc
'd'
```

---

Haml

```haml
a|
- [1].each do |x |
  = x
```

Syntax tree

```text
Document
  Text "a|"
  Control "- [1].each do |x |"
    Output "= x"
```

HTML

```html
a|
1
```

### Multiline attributes

Haml

```haml
%div{title: "hello
  world #{name}"}
```

Local variables

```json
{"name":"<&"}
```

Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{title: \"hello\n  world \#{name}\"}"
```

HTML

```html
<div title="hello
world &lt;&amp;"></div>
```

---

Haml

```haml
%input{ |
  type: "checkbox" |
} |
%hr
```

Syntax tree

```text
Document
  Tag "input"
    HashAttributes "{ |\n  type: \"checkbox\" |\n}"
  Tag "hr"
```

HTML

```html
<input type="checkbox">
<hr>
```

---

Hamli accepts this block parameter list. Haml 7.5.2 raises a Ruby syntax error.

Haml

```haml
%p{title: [1].map { |x |
  x |
  2 }.first || 0}
```

Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{title: [1].map { |x |\n  x |\n  2 }.first || 0}"
```

HTML

```html
<p title="3"></p>
```

---

Haml

```haml
%a{href: path,
   title: description} Account
```

Local variables

```json
{"path":"/account","description":"Manage your profile"}
```

Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{href: path,\n   title: description}"
    Text "Account"
```

HTML

```html
<a href="/account" title="Manage your profile">Account</a>
```

---

Haml

```haml
%div{ a: <<~X,
  hi
  X
  b: 2 }
```

Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ a: <<~X,\n  hi\n  X\n  b: 2 }"
```

HTML

```html
<div a="hi
" b="2"></div>
```

---

Haml

```haml
- b = 2
- rest = { c: 3 }
%div{ a: 1,
      b:,
      **rest }
```

Syntax tree

```text
Document
  Control "- b = 2"
  Control "- rest = { c: 3 }"
  Tag "div"
    HashAttributes "{ a: 1,\n      b:,\n      **rest }"
```

HTML

```html
<div a="1" b="2" c="3"></div>
```

### Line numbers after a continuation

Haml

```haml
- if true
  %p{a: 1 + 1,
    b: 2 + 2}
  = __LINE__
```

Syntax tree

```text
Document
  Control "- if true"
    Tag "p"
      HashAttributes "{a: 1 + 1,\n    b: 2 + 2}"
    Output "= __LINE__"
```

HTML

```html
<p a="2" b="4"></p>
4
```

### Line numbers in Ruby blocks

Haml

```haml
= 'start'
= __LINE__
= 1.times do
  = __LINE__
- if true
  - row = __LINE__
  %p= [row, __LINE__].join('/')
= __LINE__
```

Syntax tree

```text
Document
  Output "= 'start'"
  Output "= __LINE__"
  Output "= 1.times do"
    Output "= __LINE__"
  Control "- if true"
    Control "- row = __LINE__"
    Tag "p"
      Output "= [row, __LINE__].join('/')"
  Output "= __LINE__"
```

HTML

```html
start
2
1<p>6/7</p>
8
```

### Line numbers in adjacent interpolations

Haml

```haml
a#{__LINE__}
#{__LINE__}
#{__LINE__}b
- row = __LINE__
#{row}/#{__LINE__}
```

Syntax tree

```text
Document
  InterpolatedText "a\#{__LINE__}"
    Interpolation "\#{__LINE__}"
  InterpolatedText "\#{__LINE__}"
    Interpolation "\#{__LINE__}"
  InterpolatedText "\#{__LINE__}b"
    Interpolation "\#{__LINE__}"
  Control "- row = __LINE__"
  InterpolatedText "\#{row}/\#{__LINE__}"
    Interpolation "\#{row}"
    Interpolation "\#{__LINE__}"
```

HTML

```html
a1
2
3b
4/5
```

### Line numbers in multiline attribute values

Haml

```haml
%i{title: [0,
  __LINE__],
  id: 7}= __LINE__
= __LINE__
```

Syntax tree

```text
Document
  Tag "i"
    HashAttributes "{title: [0,\n  __LINE__],\n  id: 7}"
    Output "= __LINE__"
  Output "= __LINE__"
```

HTML

```html
<i id="7" title="[0, 2]">3</i>
4
```

### Line numbers after a heredoc

Haml

```haml
%i{title: <<~TEXT,
  note
  TEXT
  id: __LINE__}= __LINE__
= __LINE__
```

Syntax tree

```text
Document
  Tag "i"
    HashAttributes "{title: <<~TEXT,\n  note\n  TEXT\n  id: __LINE__}"
    Output "= __LINE__"
  Output "= __LINE__"
```

HTML

```html
<i id="4" title="note
">4</i>
5
```

### Line numbers after static attributes

Haml

```haml
%p{id: 'top',
  title: 'link'}
  = __LINE__
%p{id: 'end',
  title: 'back'}= __LINE__
= __LINE__
```

Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{id: 'top',\n  title: 'link'}"
    Output "= __LINE__"
  Tag "p"
    HashAttributes "{id: 'end',\n  title: 'back'}"
    Output "= __LINE__"
  Output "= __LINE__"
```

HTML

```html
<p id="top" title="link">
3
</p>
<p id="end" title="back">5</p>
6
```

### Line numbers around style and script filters

Haml

```haml
:css
  p { margin: 0 }
= __LINE__
:css
  p { width: #{__LINE__}em;
      height: #{__LINE__}em }


= __LINE__
:javascript
  run();
= __LINE__
:javascript
  read(#{__LINE__});
  write(#{__LINE__});
= __LINE__
```

Syntax tree

```text
Document
  Filter "css"
  Output "= __LINE__"
  Filter "css"
    Interpolation "\#{__LINE__}"
    Interpolation "\#{__LINE__}"
  Output "= __LINE__"
  Filter "javascript"
  Output "= __LINE__"
  Filter "javascript"
    Interpolation "\#{__LINE__}"
    Interpolation "\#{__LINE__}"
  Output "= __LINE__"
```

HTML

```html
<style>
  p { margin: 0 }
</style>
3
<style>
  p { width: 5em;
      height: 6em }
</style>
9
<script>
  run();
</script>
12
<script>
  read(14);
  write(15);
</script>
16
```

### Line numbers after blank lines in filters

Haml

```haml
:plain
  start

= __LINE__
:plain
  x#{__LINE__}
= 7
= __LINE__
:preserve
  end

= __LINE__
:ruby
  row = __LINE__

= [row, __LINE__].join('/')
```

Syntax tree

```text
Document
  Filter "plain"
  Output "= __LINE__"
  Filter "plain"
    Interpolation "\#{__LINE__}"
  Output "= 7"
  Output "= __LINE__"
  Filter "preserve"
  Output "= __LINE__"
  Filter "ruby"
  Output "= [row, __LINE__].join('/')"
```

HTML

```html
start
4
x6

7
8
end&#x000A;
12
14/16
```

## Filters

See [filter dependencies](haml_guide.md#61-filter-dependencies) for the gems needed to render these examples.

### Plain and escaped text

Haml

```haml
:plain
  %p This is text
```

Syntax tree

```text
Document
  Filter "plain"
```

HTML

```html
%p This is text
```

---

Haml

```haml
:escaped
  <strong>News & events</strong>
```

Syntax tree

```text
Document
  Filter "escaped"
```

HTML

```html
&lt;strong&gt;News &amp; events&lt;/strong&gt;
```

---

Haml

```haml
:preserve
  First line
  Second line
```

Syntax tree

```text
Document
  Filter "preserve"
```

HTML

```html
First line&#x000A;Second line&#x000A;
```

---

Haml

```haml
:preserve
  first

%p next
```

Syntax tree

```text
Document
  Filter "preserve"
  Tag "p"
    Text "next"
```

HTML

```html
first&#x000A;
<p>next</p>
```

### JavaScript, CSS and CDATA

Haml

```haml
:javascript
  showMenu();
```

Syntax tree

```text
Document
  Filter "javascript"
```

HTML

```html
<script>
  showMenu();
</script>
```

---

Haml

```haml
:css
  .notice { color: green; }
```

Syntax tree

```text
Document
  Filter "css"
```

HTML

```html
<style>
  .notice { color: green; }
</style>
```

---

Haml

```haml
:cdata
  score < 10
```

Syntax tree

```text
Document
  Filter "cdata"
```

HTML

```html
<![CDATA[
    score < 10
]]>
```

### Markdown

Haml

```haml
:markdown
  # Notes
  Plain paragraph text.
```

Syntax tree

```text
Document
  Filter "markdown"
```

HTML

```html
<h1>Notes</h1>

<p>Plain paragraph text.</p>

```

---

Haml

```haml
:markdown
  # #{title}
  #{symbols}
  Next line.
```

Local variables

```json
{"title":"<Guide>","symbols":"<&>"}
```

Syntax tree

```text
Document
  Filter "markdown"
    Interpolation "\#{title}"
    Interpolation "\#{symbols}"
```

HTML

```html
<h1><Guide></h1>

<p>&lt;&amp;&gt;
Next line.</p>

```

### CoffeeScript

Haml

```haml
:coffee
  greet = ->
    console.log('ready')
```

Syntax tree

```text
Document
  Filter "coffee"
```

HTML

```html
<script>
  (function() {
    var greet;
  
    greet = function() {
      return console.log('ready');
    };
  
  }).call(this);
</script>
```

---

Haml

```haml
:coffeescript
  console.log('ready')
```

Syntax tree

```text
Document
  Filter "coffeescript"
```

HTML

```html
<script>
  (function() {
    console.log('ready');
  
  }).call(this);
</script>
```

### ERB and Ruby

Haml

```haml
:erb
  <p><%= 2 + 3 %></p>
```

Syntax tree

```text
Document
  Filter "erb"
```

HTML

```html
<p>5</p>

```

---

Haml

```haml
:ruby
  x = 42
  line = __LINE__
= x
= line
= __LINE__
```

Syntax tree

```text
Document
  Filter "ruby"
  Output "= x"
  Output "= line"
  Output "= __LINE__"
```

HTML

```html
42
3
6
```

### Indentation in filters

Haml

```haml
%div
  :javascript
    if (ok) {
      run();
    }
```

Syntax tree

```text
Document
  Tag "div"
    Filter "javascript"
```

HTML

```html
<div>
<script>
  if (ok) {
    run();
  }
</script>
</div>
```

---

Haml

```haml
:javascript
 void 0;
:javascript
   const text = `a
   b`;
```

Syntax tree

```text
Document
  Filter "javascript"
  Filter "javascript"
```

HTML

```html
<script>
  void 0;
</script>
<script>
    const text = `a
    b`;
</script>
```

### Interpolation in filters

Haml

```haml
:javascript
  x = #{[1,
    2].size};
```

Syntax tree

```text
Document
  Filter "javascript"
    Interpolation "\#{[1,\n    2].size}"
```

HTML

```html
<script>
  x = 2;
</script>
```

---

Haml

```haml
:escaped
  <#{[1,
    2].join('&')}>
```

Syntax tree

```text
Document
  Filter "escaped"
    Interpolation "\#{[1,\n    2].join('&')}"
```

HTML

```html
&lt;1&amp;2&gt;
```

---

Haml

```haml
:plain
  \#{1} #{1}
```

Syntax tree

```text
Document
  Filter "plain"
    Interpolation "\#{1}"
```

HTML

```html
#{1} 1

```

### Line numbers in filters

Haml

```haml
:plain
  a#{1 +
    __LINE__}b
= __LINE__
```

Syntax tree

```text
Document
  Filter "plain"
    Interpolation "\#{1 +\n    __LINE__}"
  Output "= __LINE__"
```

HTML

```html
a4b

4
```

---

Hamli reports the original line numbers inside the filters. Haml 7.5.2 reports 1 and 5 instead of 3 and 6.

Haml

```haml
:preserve

  #{__LINE__}
:javascript

  #{__LINE__}
= __LINE__
```

Syntax tree

```text
Document
  Filter "preserve"
    Interpolation "\#{__LINE__}"
  Filter "javascript"
    Interpolation "\#{__LINE__}"
  Output "= __LINE__"
```

HTML

```html
3&#x000A;
<script>
  6
</script>
7
```

### Empty filters and the next line

Haml

```haml
:plain
= { :a => "Bar",      |
    :b => "Baz" }[:a] |
```

Syntax tree

```text
Document
  Filter "plain"
  Output "= { :a => \"Bar\",      :b => \"Baz\" }[:a]"
```

HTML

```html

Bar
```

---

Haml

```haml
%pre
  Foo
  :plain
  Bar
```

Syntax tree

```text
Document
  Tag "pre"
    Text "Foo"
    Filter "plain"
    Text "Bar"
```

HTML

```html
<pre>Foo

Bar</pre>
```

---

Haml

```haml
:ruby
  line = __LINE__
= line
= __LINE__
```

Syntax tree

```text
Document
  Filter "ruby"
  Output "= line"
  Output "= __LINE__"
```

HTML

```html
2
4
```

## Syntax errors

### Indentation

Haml

```haml
  👉%p Hello
👈
```

Parse errors

```text
unexpected indentation
```

---

Haml

```haml
%main
  %article
      👉%p Hello
👈
```

Parse errors

```text
unexpected indentation
```

---

Haml

```haml
%main
    %article
  👉%footer
👈
```

Parse errors

```text
unexpected indentation
```

---

Blank lines before the indented line still count toward its line number.

Haml

```haml


  👉%p note
👈
```

Parse errors

```text
unexpected indentation
```

### Conflicting content

Haml

```haml
%p Hello
  👉%strong Ruby
👈
```

Parse errors

```text
unexpected indentation
```

---

Haml

```haml
%p
  Hello
  %strong Ruby
```

Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
    Tag "strong"
      Text "Ruby"
```

HTML

```html
<p>
Hello
<strong>Ruby</strong>
</p>
```

---

Haml

```haml
%br/ 👉Hello👈
```

Parse errors

```text
self-closing tag cannot have content
```

---

Haml

```haml
%br/
  👉Hello
👈
```

Parse errors

```text
unexpected indentation
```

---

Hamli rejects the nested tag during parsing. Haml 7.5.2 generates Ruby that raises a `SyntaxError`.

Haml

```haml
= 👉title👈
  %span More
```

Parse errors

```text
cannot nest content under an output expression
```

### Missing shortcut names

Haml

```haml
%article👉#👈
```

Parse errors

```text
unsupported syntax
```

---

Haml

```haml
%article👉.👈
```

Parse errors

```text
unsupported syntax
```

### Incomplete attributes

Haml

```haml
%a👉{👈href: "/help"
```

Parse errors

```text
unclosed attribute hash
```

---

Hamli reports the missing closing parenthesis. Haml 7.5.2 renders `<a href="/help">-#</a>` instead.

Haml

```haml
%a👉(👈href="/help"
```

Parse errors

```text
unclosed attribute list
```

---

Haml

```haml
%a(href=👉👈)
```

Parse errors

```text
invalid attribute list
```

---

An unbalanced quote inside the hash also leaves the hash unclosed, and the error points at the opening brace.

Haml

```haml
%p👉{👈title: 'note}
```

Parse errors

```text
unclosed attribute hash
```

---

Haml

```haml
%div
  %p👉{👈'title => 'note'}
```

Parse errors

```text
unclosed attribute hash
```

### Unclosed expressions

Haml

```haml
%p👉[👈user
```

Parse errors

```text
unclosed object reference
```

---

Hamli reports the missing closing brace. Haml 7.5.2 raises a `NoMethodError`.

Haml

```haml
%p Hello 👉#{name👈
```

Parse errors

```text
unclosed interpolation
```

### Unmatched control lines

Haml

```haml
- 👉else👈
  %p Missing
```

Parse errors

```text
unexpected else
```

---

Haml

```haml
- if true
  %p Hello
- 👉end👈
```

Parse errors

```text
explicit end
```

## Parser edge cases

### Indented content after empty and inline comments

Haml

```haml
/
  %p hidden
/ inline
  👉%p invalid
👈%footer
```

Syntax tree

```text
Document
  HtmlComment "/"
    Tag "p"
      Text "hidden"
  HtmlComment "/ inline"
  Tag "footer"
```

Parse errors

```text
unexpected indentation
```

### A dangling comma

Haml

```haml
=foo,👉👈
```

Syntax tree

```text
Document
  Output "= foo,"
```

Parse errors

```text
expected Ruby continuation
```

### Unclosed reference after indexing

Haml

```haml
%p👉[👈items[0]
```

Parse errors

```text
unclosed object reference
```

### Unclosed outer attribute hash

Haml

```haml
%p👉{👈data: {a: 1}
```

Parse errors

```text
unclosed attribute hash
```

### Unclosed interpolation after Japanese text

Haml

```haml
日本語👉#{items.map { |x| x }👈
```

Parse errors

```text
unclosed interpolation
```

### A class variable attribute

Haml

```haml
%div(a=@@b)
```

Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(a=@@b)"
      HtmlAttribute "a"
        RubyExpression "@@b"
```

### An instance variable attribute

Haml

```haml
%div(a=@b)
```

Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(a=@b)"
      HtmlAttribute "a"
        RubyExpression "@b"
```

### A global variable attribute

Haml

```haml
%div(a=$b)
```

Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(a=$b)"
      HtmlAttribute "a"
        RubyExpression "$b"
```

### An object reference and prefix

Haml

```haml
%div[@user, :greeting]
```

Syntax tree

```text
Document
  Tag "div"
    ObjectReference "[@user, :greeting]"
```

### An object reference and a hash

Haml

```haml
%div[user]{:class => 'alpha bravo'}
```

Syntax tree

```text
Document
  Tag "div"
    ObjectReference "[user]"
    HashAttributes "{:class => 'alpha bravo'}"
```

### A comma continuation

Haml

```haml
= a,
    b
```

Syntax tree

```text
Document
  Output "= a, b"
```

### A blank line after a comma

Haml

```haml
= a,

  b
```

Syntax tree

```text
Document
  Output "= a, b"
```

### A pipe continuation

Haml

```haml
- a |
  b |
```

Syntax tree

```text
Document
  Control "- a b"
```

### A block parameter

Haml

```haml
- a do |b|
```

Syntax tree

```text
Document
  Control "- a do |b|"
```

### Nested siblings in a Ruby block

Haml

```haml
- a do |b|
  .row
    .cell
  .row
    .cell
```

Syntax tree

```text
Document
  Control "- a do |b|"
    Tag "div"
      Class ".row"
      Tag "div"
        Class ".cell"
    Tag "div"
      Class ".row"
      Tag "div"
        Class ".cell"
```

### Multiline interpolation

Haml

```haml
:javascript
  #{a(
    b
  )}
```

Syntax tree

```text
Document
  Filter "javascript"
    Interpolation "\#{a(\n    b\n  )}"
```

## Rendering edge cases

### The first attribute raises after begin

Haml

```haml
- begin
  %i{title: raise}
- rescue
  ok
```

HTML

```html
ok
```

### A yielding helper returns a number

Haml

```haml
= 2.times do
  inside
```

HTML

```html
2
```

### A trimmed tag at the start of a branch

Haml

```haml
a
- if true
  %b> c
```

HTML

```html
a<b>c</b>
```

### Plain text

Haml

```haml
:plain
  hello
```

HTML

```html
hello
```

### Multiline Markdown

Haml

```haml
:markdown
  hello
  line #{1 +
    __LINE__}
```

HTML

```html
<p>hello
line 5</p>

```

### An empty plain filter

Haml

```haml
:plain
```

HTML

```html

```

### A trimmed sibling after a loop

Haml

```haml
- xs.each do |i|
  %i= i
%b> B
```

Local variables

```json
{"xs":[1,2]}
```

HTML

```html
<i>1</i>
<i>2</i>
<b>B</b>
```

### A trimmed sibling after unless

Haml

```haml
- unless false
  A
%b> B
```

HTML

```html
A
<b>B</b>
```

### Nested conditions before a trimmed tag

Haml

```haml
- if true
  - if true
    A
%b> B
```

HTML

```html
A<b>B</b>
```

### A space before a continuation marker

Haml

```haml
one |
  two |
%b> B
```

HTML

```html
one two <b>B</b>
```

### An interpolated plain filter

Haml

```haml
:plain
  t #{x}
%b> B
```

Local variables

```json
{"x":"X"}
```

HTML

```html
t X
<b>B</b>
```

### A Haml comment before a trimmed tag

Haml

```haml
A
-# hidden
%b> B
```

HTML

```html
A
<b>B</b>
```

## Interpolation boundaries

Each pair shows the full interpolation and the Ruby expression inside it, in source order. An empty list means the parser found no interpolation nodes.

### Text and tags

Haml

```haml
#@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
#@foo.bar
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
#@foo{a: 1}
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
%p #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
%p #$PROGRAM_NAME
```

Interpolations

```json
[["#$PROGRAM_NAME","$PROGRAM_NAME"]]
```

---

Haml

```haml
%p #$0 #$1
```

Interpolations

```json
[["#$0","$0"],["#$1","$1"]]
```

---

Haml

```haml
%p 日本#@foo語#{1 + 1}#$PROGRAM_NAME
```

Interpolations

```json
[["#@foo","@foo"],["#{1 + 1}","1 + 1"],["#$PROGRAM_NAME","$PROGRAM_NAME"]]
```

---

Haml

```haml
%p!#@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
%p{a: 1}#@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
%p<#@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
== #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
! #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
!#@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
\#@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
a #@foo |
  b |
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
/ #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
%p{a: 1}##@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

### Expressions after tag attributes and whitespace markers

Haml

```haml
%p{a: 1}#{1 + 1}
```

Interpolations

```json
[["#{1 + 1}","1 + 1"]]
```

HTML

```html
<p a="1">2</p>
```

---

Haml

```haml
%p(a)#{1 + 1}
```

Interpolations

```json
[["#{1 + 1}","1 + 1"]]
```

HTML

```html
<p a="true">2</p>
```

---

Haml

```haml
%p<#{1 + 1}
```

Interpolations

```json
[["#{1 + 1}","1 + 1"]]
```

HTML

```html
<p>2</p>
```

---

Haml

```haml
.a>#{1 + 1}
```

Interpolations

```json
[["#{1 + 1}","1 + 1"]]
```

HTML

```html
<div class="a">2</div>
```

### Filters

Haml

```haml
:cdata
  #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
:coffee
  a = '#@foo'
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
:css
  #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
:escaped
  #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
:javascript
  #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
:plain
  #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

---

Haml

```haml
:preserve
  #@foo
```

Interpolations

```json
[["#@foo","@foo"]]
```

### Literal text, attributes, and filters

Haml

```haml
a \#@foo
```

Interpolations

```json
[]
```

HTML

```html
a #@foo
```

---

Haml

```haml
a \#$PROGRAM_NAME
```

Interpolations

```json
[]
```

HTML

```html
a #$PROGRAM_NAME
```

---

Haml

```haml
a \#@@foo
```

Interpolations

```json
[]
```

HTML

```html
a #@@foo
```

---

Haml

```haml
%div#@foo
```

Interpolations

```json
[]
```

HTML

```html
<div id="@foo"></div>
```

---

Haml

```haml
%div#@foo.bar text
```

Interpolations

```json
[]
```

HTML

```html
<div class="bar" id="@foo">text</div>
```

---

Haml

```haml
.a#@foo
```

Interpolations

```json
[]
```

HTML

```html
<div class="a" id="@foo"></div>
```

---

Haml

```haml
%p(title="#@foo")
```

Interpolations

```json
[]
```

HTML

```html
<p title="#@foo"></p>
```

---

Haml

```haml
%p(title="#$PROGRAM_NAME")
```

Interpolations

```json
[]
```

HTML

```html
<p title="#$PROGRAM_NAME"></p>
```

---

Haml

```haml
%p(title="\#@foo")
```

Interpolations

```json
[]
```

HTML

```html
<p title="#@foo"></p>
```

---

Haml

```haml
%p(title='#@foo')
```

Interpolations

```json
[]
```

HTML

```html
<p title="#@foo"></p>
```

---

Haml

```haml
%p(title='\#@foo')
```

Interpolations

```json
[]
```

HTML

```html
<p title="#@foo"></p>
```

---

Haml

```haml
/ \#@foo
```

Interpolations

```json
[]
```

HTML

```html
<!-- #@foo -->
```

---

Haml

```haml
:erb
  #@foo
```

Interpolations

```json
[]
```

HTML

```html
#@foo

```

---

Haml

```haml
:escaped
  \#@foo
```

Interpolations

```json
[]
```

HTML

```html
#@foo
```

---

Haml

```haml
:javascript
  \#@foo
```

Interpolations

```json
[]
```

HTML

```html
<script>
  #@foo
</script>
```
