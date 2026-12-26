# Haml

Each example shows a template and its rendered HTML or the errors reported by the parser.
Each valid example includes a collapsible syntax tree showing how Hamli parses the template. The examples run as standalone templates. A local variable such as `title` represents data a Rails view might receive from a controller or partial.

1. [Elements](#elements)
2. [Text and comments](#text-and-comments)
3. [Classes and IDs](#classes-and-ids)
4. [Attributes](#attributes)
5. [Attribute values](#attribute-values)
6. [Attribute merging and object references](#attribute-merging-and-object-references)
7. [Ruby output and interpolation](#ruby-output-and-interpolation)
8. [Control flow](#control-flow)
9. [Whitespace](#whitespace)
10. [Multiline expressions](#multiline-expressions)
11. [Filters](#filters)
12. [Syntax errors](#syntax-errors)

## Elements

Read indentation as a tree. Lines at the same indentation are siblings. A deeper line belongs to the element above it. Moving back out ends that element without a closing tag.

### Tags and inline content

Write `%` followed by a tag name. Haml supplies the closing tag for `div`.

Haml

```haml
%div
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
```

</details>

HTML

```html
<div></div>
```

To put text inside the element, leave a space after the tag name and write the text on the same line.

Haml

```haml
%div Hello world
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Text "Hello world"
```

</details>

HTML

```html
<div>Hello world</div>
```

### Nesting

Indent a tag beneath another tag to make it a child of that element.

Haml

```haml
%div
  %div
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Tag "div"
```

</details>

HTML

```html
<div>
<div></div>
</div>
```

The child can have its own inline content. Here the heading belongs to the article.

Haml

```haml
%article
  %h2 Hello
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Tag "h2"
      Text "Hello"
```

</details>

HTML

```html
<article>
<h2>Hello</h2>
</article>
```

In a Rails view, a heading and a summary can share a parent. Align the two children, then return to the left margin to put the footer outside the article.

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

<details>
<summary>Syntax tree</summary>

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

</details>

HTML

```html
<article>
<h2>Release notes</h2>
<p>Two new filters</p>
</article>
<footer>Read more</footer>
```

### Void elements

HTML void elements such as `br` and `img` have no closing tag. Haml recognizes these names automatically. Use a slash only when you intend the element to have no content.

Haml

```haml
%br
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "br"
```

</details>

HTML

```html
<br>
```

A trailing `/` explicitly marks a tag as empty. For `br`, both forms produce the same HTML.

Haml

```haml
%br/
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "br"
```

</details>

HTML

```html
<br>
```

An image can have attributes even though it has no content. Put the attributes in parentheses after `%img`.

Haml

```haml
%img(src="/logo.png" alt="Logo")
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "img"
    HtmlAttributes "(src=\"/logo.png\" alt=\"Logo\")"
      HtmlAttribute "src"
        String "\"/logo.png\""
      HtmlAttribute "alt"
        String "\"Logo\""
```

</details>

HTML

```html
<img alt="Logo" src="/logo.png">
```

### Tag names

A hyphen can be part of a tag name. In `%turbo-frame#notifications`, the tag name ends at `#`, which introduces the ID.

Haml

```haml
%turbo-frame#notifications
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "turbo-frame"
    Id "#notifications"
```

</details>

HTML

```html
<turbo-frame id="notifications"></turbo-frame>
```

A colon is also part of the tag name. Haml keeps the prefix in `svg:path`.

Haml

```haml
%svg:path
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "svg:path"
```

</details>

HTML

```html
<svg:path></svg:path>
```

Haml preserves capitalization, including the uppercase `G` in `linearGradient`.

Haml

```haml
%linearGradient
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "linearGradient"
```

</details>

HTML

```html
<linearGradient></linearGradient>
```

### Doctype

Place `!!!` at the start of a document to emit the default HTML5 doctype.

Haml

```haml
!!!
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Doctype "!!!"
```

</details>

HTML

```html
<!DOCTYPE html>
```

Use `!!! 5` to request HTML5 explicitly.

Haml

```haml
!!! 5
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Doctype "!!! 5"
```

</details>

HTML

```html
<!DOCTYPE html>
```

## Text and comments

The first character of a line can change its meaning. Use a backslash to print a marker literally, a slash to send a comment to the browser, or `-#` to leave a note in the template only.

### Plain text

A line of ordinary text passes through to the output.

Haml

```haml
Hello
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Text "Hello"
```

</details>

HTML

```html
Hello
```

A slash inside a paragraph is part of its text. At the start of a line it would open a comment.

Haml

```haml
%p /docs
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "/docs"
```

</details>

HTML

```html
<p>/docs</p>
```

### Escaping the first character

Start a line with `\` to write a character that would otherwise introduce Haml syntax. The backslash disappears from the output.

Haml

```haml
\%article
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Text "%article"
```

</details>

HTML

```html
%article
```

The same escape lets you print a leading `=` without evaluating Ruby.

Haml

```haml
\= total
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Text "= total"
```

</details>

HTML

```html
= total
```

Use it before `-` to keep the hyphen in the text.

Haml

```haml
\- Draft
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Text "- Draft"
```

</details>

HTML

```html
- Draft
```

### HTML comments

Start a line with `/` to include a comment in the HTML.

Haml

```haml
/ Main navigation
```

<details>
<summary>Syntax tree</summary>

```text
Document
  HtmlComment "/ Main navigation"
```

</details>

HTML

```html
<!-- Main navigation -->
```

Indent Haml beneath the slash to render markup inside the comment.

Haml

```haml
/
  %div Preview
```

<details>
<summary>Syntax tree</summary>

```text
Document
  HtmlComment "/"
    Tag "div"
      Text "Preview"
```

</details>

HTML

```html
<!--
<div>Preview</div>
-->
```

A condition in brackets produces a conditional comment.

Haml

```haml
/[if IE]
  %div Legacy browser
```

<details>
<summary>Syntax tree</summary>

```text
Document
  HtmlComment "/[if IE]"
    Tag "div"
      Text "Legacy browser"
```

</details>

HTML

```html
<!--[if IE]>
<div>Legacy browser</div>
<![endif]-->
```

An HTML comment still evaluates the Haml inside it. The result is visible in the page source.

Haml

```haml
/
  = build
```

Local variables

```json
{"build":"Build 42"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  HtmlComment "/"
    Output "= build"
```

</details>

HTML

```html
<!--
Build 42
-->
```

### Haml comments

Use `-#` for a note that readers of the HTML should never see.

Haml

```haml
-# Internal note
```

<details>
<summary>Syntax tree</summary>

```text
Document
  HamlComment "-# Internal note"
```

</details>

HTML

```html
```

Inside an element, the comment disappears and the element remains.

Haml

```haml
%div
  -# Hidden note
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    HamlComment "-# Hidden note"
```

</details>

HTML

```html
<div>
</div>
```

Indent a whole block under `-#` to omit it, including its nested lines.

Haml

```haml
-#
  Draft
    Not published
```

<details>
<summary>Syntax tree</summary>

```text
Document
  HamlComment "-#\n  Draft\n    Not published"
```

</details>

HTML

```html
```

## Classes and IDs

A class describes a group of elements. An ID identifies one element on the page. The shortcuts follow the tag name without spaces.

Haml

```haml
%article.post#featured Latest release
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Class ".post"
    Id "#featured"
    Text "Latest release"
```

</details>

HTML

```html
<article class="post" id="featured">Latest release</article>
```

### Class and ID shortcuts

Write `.card` to give an element the class `card`. Without a tag name, Haml supplies a `div`.

Haml

```haml
.card
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Class ".card"
```

</details>

HTML

```html
<div class="card"></div>
```

Use `#` for an ID.

Haml

```haml
#navigation
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Id "#navigation"
```

</details>

HTML

```html
<div id="navigation"></div>
```

Follow the shortcut with a space to add inline content.

Haml

```haml
.notice Hello
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Class ".notice"
    Text "Hello"
```

</details>

HTML

```html
<div class="notice">Hello</div>
```

Combine the shortcuts to set both attributes on the same element.

Haml

```haml
.card#featured
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Class ".card"
    Id "#featured"
```

</details>

HTML

```html
<div class="card" id="featured"></div>
```

### Combining shortcuts

Append each class with its own dot. Haml joins the names with spaces.

Haml

```haml
%article.card.featured
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Class ".card"
    Class ".featured"
```

</details>

HTML

```html
<article class="card featured"></article>
```

An ID can precede the classes.

Haml

```haml
%article#main.card.featured
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Id "#main"
    Class ".card"
    Class ".featured"
```

</details>

HTML

```html
<article class="card featured" id="main"></article>
```

Moving the ID to the end produces the same HTML.

Haml

```haml
%article.card.featured#main
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Class ".card"
    Class ".featured"
    Id "#main"
```

</details>

HTML

```html
<article class="card featured" id="main"></article>
```

### Repeated shortcuts

When two ID shortcuts appear on one tag, the last one wins.

Haml

```haml
%article#draft#published
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Id "#draft"
    Id "#published"
```

</details>

HTML

```html
<article id="published"></article>
```

Repeating a class shortcut keeps both occurrences.

Haml

```haml
%article.card.card
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Class ".card"
    Class ".card"
```

</details>

HTML

```html
<article class="card card"></article>
```

## Attributes

Use parentheses for simple values and a Ruby hash for expressions. Both forms can read local variables. In Rails, those variables often come from the locals passed to a partial.

### HTML-style attributes

Write attributes in parentheses after the tag name. Quote a literal value.

Haml

```haml
%a(href="/docs")
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

</details>

HTML

```html
<a href="/docs"></a>
```

The `attr_quote` option changes the quotes in the rendered HTML. The template stays the same.

Haml

```haml
%a(href="/docs")
```

Options

```json
{"attr_quote":"'"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

</details>

HTML

```html
<a href='/docs'></a>
```

Leave a variable name unquoted to read its value.

Haml

```haml
%a(href=url)
```

Local variables

```json
{"url":"/docs"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(href=url)"
      HtmlAttribute "href"
        RubyExpression "url"
```

</details>

HTML

```html
<a href="/docs"></a>
```

Separate attributes with spaces.

Haml

```haml
%a(href=url title=label)
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(href=url title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

</details>

HTML

```html
<a href="/docs" title="Documentation"></a>
```

You can also put them on separate lines inside the parentheses.

Haml

```haml
%a(href=url
   title=label)
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(href=url\n   title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

</details>

HTML

```html
<a href="/docs" title="Documentation"></a>
```

### Ruby hashes

Use braces to supply attributes as a Ruby hash. Here the symbol `:href` supplies the name and `url` supplies the value.

Haml

```haml
%a{ :href => url }
```

Local variables

```json
{"url":"/docs"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HashAttributes "{ :href => url }"
```

</details>

HTML

```html
<a href="/docs"></a>
```

A comma separates entries, including when the next entry starts on a new line.

Haml

```haml
%a{ :href => url,
    :title => label }
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HashAttributes "{ :href => url,\n    :title => label }"
```

</details>

HTML

```html
<a href="/docs" title="Documentation"></a>
```

Both forms can appear on the same tag.

Haml

```haml
%a(href="/help"){title: "Read the guide"} Help
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/help\")"
      HtmlAttribute "href"
        String "\"/help\""
    HashAttributes "{title: \"Read the guide\"}"
    Text "Help"
```

</details>

HTML

```html
<a href="/help" title="Read the guide">Help</a>
```

A Ruby hash can compute an attribute value. This link uses the same page number for its URL and its label.

Haml

```haml
%a{href: "/posts?page=#{page}"} Page #{page}
```

Local variables

```json
{"page":2}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HashAttributes "{href: \"/posts?page=\#{page}\"}"
    InterpolatedText "Page \#{page}"
      Interpolation "\#{page}"
```

</details>

HTML

```html
<a href="/posts?page=2">Page 2</a>
```

### Punctuation in attribute names

Inside parentheses, `#` can start an attribute name without setting the element ID.

Haml

```haml
%p(#foo=name)
```

Local variables

```json
{"name":"<&"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    HtmlAttributes "(#foo=name)"
      HtmlAttribute "#foo"
        RubyExpression "name"
```

</details>

HTML

```html
<p #foo="&lt;&amp;"></p>
```

A name can also contain `@` and dots. A closing brace inside the quoted value is literal text.

Haml

```haml
%div(@click.stop="}")
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    HtmlAttributes "(@click.stop=\"}\")"
      HtmlAttribute "@click.stop"
        String "\"}\""
```

</details>

HTML

```html
<div @click.stop="}"></div>
```

### Overlapping attribute names

Two different keys can expand to the same HTML name. Here the nested `aria` hash and the explicit `aria-a` key produce duplicate attributes. Avoid this combination.

Haml

```haml
%a{'aria-a': 2, aria: {a: 1}}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HashAttributes "{'aria-a': 2, aria: {a: 1}}"
```

</details>

HTML

```html
<a aria-a="1" aria-a="2"></a>
```

### Local variables in attributes

Reading a local variable in an attribute leaves it available to later expressions, even when its name resembles a compiler temporary.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- _hamli_attribute_0 = 'en'"
  Tag "a"
    HashAttributes "{title: name, lang: _hamli_attribute_0}"
  Output "= _hamli_attribute_0"
```

</details>

HTML

```html
<a lang="en" title="x"></a>
en
```

## Attribute values

Whether a false value removes an attribute depends on its name. Check the rendered HTML when a browser or a JavaScript controller depends on the difference between a missing attribute and the string `"false"`.

### Boolean attributes

An attribute without an explicit value receives `true`. For an ordinary attribute, Haml writes that value as text.

Haml

```haml
%div(custom)
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    HtmlAttributes "(custom)"
      HtmlAttribute "custom"
```

</details>

HTML

```html
<div custom="true"></div>
```

For a recognized boolean attribute such as `disabled`, the name alone expresses the enabled state.

Haml

```haml
%button(disabled)
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "button"
    HtmlAttributes "(disabled)"
      HtmlAttribute "disabled"
```

</details>

HTML

```html
<button disabled></button>
```

A local variable can control whether the attribute appears.

Haml

```haml
%input(checked=selected)
```

Local variables

```json
{"selected":true}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "input"
    HtmlAttributes "(checked=selected)"
      HtmlAttribute "checked"
        RubyExpression "selected"
```

</details>

HTML

```html
<input checked>
```

With `true`, the checkbox starts checked.

Haml

```haml
%input(type="checkbox" checked=true)
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "input"
    HtmlAttributes "(type=\"checkbox\" checked=true)"
      HtmlAttribute "type"
        String "\"checkbox\""
      HtmlAttribute "checked"
        RubyExpression "true"
```

</details>

HTML

```html
<input checked type="checkbox">
```

With `false`, the `checked` attribute disappears.

Haml

```haml
%input(type="checkbox" checked=false)
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "input"
    HtmlAttributes "(type=\"checkbox\" checked=false)"
      HtmlAttribute "type"
        String "\"checkbox\""
      HtmlAttribute "checked"
        RubyExpression "false"
```

</details>

HTML

```html
<input type="checkbox">
```

The distinction matters for false values too. In this example `custom` and `nomodule` keep the string `false`, while `pubdate` and `scoped` disappear.

Haml

```haml
%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    HashAttributes "{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}"
```

</details>

HTML

```html
<div custom="false" nomodule="false"></div>
```

Use the string `"false"` when an ARIA state must be present and explicitly false. Compare the nested boolean example below.

Haml

```haml
%button{aria: {expanded: "false"}} Details
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "button"
    HashAttributes "{aria: {expanded: \"false\"}}"
    Text "Details"
```

</details>

HTML

```html
<button aria-expanded="false">Details</button>
```

### Data and ARIA attributes

A hash under `data` expands into attributes whose names start with `data-`. Both the key and the value can come from variables.

Haml

```haml
%div{ :data => { key => value } }
```

Local variables

```json
{"key":"theme","value":"dark"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    HashAttributes "{ :data => { key => value } }"
```

</details>

HTML

```html
<div data-theme="dark"></div>
```

Each extra level contributes another part to the name.

Haml

```haml
%button{data: {dialog: {target: "help"}}} Help
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "button"
    HashAttributes "{data: {dialog: {target: \"help\"}}}"
    Text "Help"
```

</details>

HTML

```html
<button data-dialog-target="help">Help</button>
```

In these nested `aria` and `data` hashes, keys with false values are omitted.

Haml

```haml
%button{aria: {expanded: false}, data: {loading: false}} Details
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "button"
    HashAttributes "{aria: {expanded: false}, data: {loading: false}}"
    Text "Details"
```

</details>

HTML

```html
<button>Details</button>
```

Underscores in a data key become hyphens. The element ID stays separate.

Haml

```haml
%p{id: 'k', data: {a: value, a_b: 1}}
```

Local variables

```json
{"value":"x"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    HashAttributes "{id: 'k', data: {a: value, a_b: 1}}"
```

</details>

HTML

```html
<p data-a="x" data-a-b="1" id="k"></p>
```

## Attribute merging and object references

A Rails partial can use a shortcut for a permanent class and add a state class through a hash. With arrays, false entries disappear. Class names join with spaces and ID parts join with underscores.

Haml

```haml
%li.item{class: [current && "active"]}= label
```

Local variables

```json
{"current":true,"label":"Profile"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "li"
    Class ".item"
    HashAttributes "{class: [current && \"active\"]}"
    Output "= label"
```

</details>

HTML

```html
<li class="item active">Profile</li>
```

With the same template and a different state, only the permanent class remains.

Haml

```haml
%li.item{class: [current && "active"]}= label
```

Local variables

```json
{"current":false,"label":"Profile"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "li"
    Class ".item"
    HashAttributes "{class: [current && \"active\"]}"
    Output "= label"
```

</details>

HTML

```html
<li class="item">Profile</li>
```

### Combining shortcuts with attributes

A class supplied in parentheses follows the class from the shortcut.

Haml

```haml
%article.card(class="featured")
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Class ".card"
    HtmlAttributes "(class=\"featured\")"
      HtmlAttribute "class"
        String "\"featured\""
```

</details>

HTML

```html
<article class="card featured"></article>
```

An ID supplied in a hash joins the shortcut ID with an underscore.

Haml

```haml
%article#post{id: 42}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    Id "#post"
    HashAttributes "{id: 42}"
```

</details>

HTML

```html
<article id="post_42"></article>
```

When all three forms supply classes, the shortcut comes first, followed by the parenthesized value and then the Ruby hash values.

Haml

```haml
.card{class: ['featured', 'new']}(class="pinned")
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Class ".card"
    HashAttributes "{class: ['featured', 'new']}"
    HtmlAttributes "(class=\"pinned\")"
      HtmlAttribute "class"
        String "\"pinned\""
```

</details>

HTML

```html
<div class="card pinned featured new"></div>
```

### Arrays and conditional values

Use an array to add a class conditionally. A false entry drops out of the list.

Haml

```haml
%article{class: ["card", featured && "featured"]}
```

Local variables

```json
{"featured":false}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    HashAttributes "{class: [\"card\", featured && \"featured\"]}"
```

</details>

HTML

```html
<article class="card"></article>
```

In an ID array, underscores separate the parts.

Haml

```haml
%article{id: ["post", number]}
```

Local variables

```json
{"number":42}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "article"
    HashAttributes "{id: [\"post\", number]}"
```

</details>

HTML

```html
<article id="post_42"></article>
```

A scalar `false` for `class` and `nil` for `id` produce empty attributes in this example.

Haml

```haml
%p{class: false, id: nil}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    HashAttributes "{class: false, id: nil}"
```

</details>

HTML

```html
<p class="" id=""></p>
```

A hash supplied by a local can also contain a class array. Here the shared `box` class appears only once.

Haml

```haml
.box{props}
```

Local variables

```json
{"props":{"class":["box","large"]}}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Class ".box"
    HashAttributes "{props}"
```

</details>

HTML

```html
<div class="box large"></div>
```

Class order in the HTML does not decide which CSS rule wins.

### Object references

Write `%div[user]` to derive a class and ID from a record. By default, the class name is converted to snake case, so `BlogPost` becomes `blog_post`. An object can override the name with `haml_object_ref`. Hamli uses `to_key` when available and falls back to `id` when the method is absent. An unsaved record with a nil key gets the suffix `new`.

Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user]
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- user = Struct.new(:haml_object_ref, :id).new('user', 42)"
  Tag "div"
    ObjectReference "[user]"
```

</details>

HTML

```html
<div class="user" id="user_42"></div>
```

A second argument prefixes both the class and the ID.

Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user, :author]
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- user = Struct.new(:haml_object_ref, :id).new('user', 42)"
  Tag "div"
    ObjectReference "[user, :author]"
```

</details>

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- post = Struct.new(:haml_object_ref, :id, :to_key).new('post', 99, [3, 7])"
  Tag "article"
    ObjectReference "[post]"
```

</details>

HTML

```html
<article class="post" id="post_3_7"></article>
```

## Ruby output and interpolation

Use `=` when the entire value comes from Ruby and `#{...}` when an expression sits inside text. These examples use ordinary strings. Rails helpers can return HTML-safe strings, which follow different escaping rules.

### Printing a Ruby expression

Start a line with `=` to insert the value of a Ruby expression.

Haml

```haml
= greeting
```

Local variables

```json
{"greeting":"Hello"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "= greeting"
```

</details>

HTML

```html
Hello
```

Put `=` immediately after a tag name to insert the value inside the element.

Haml

```haml
%div= title
```

Local variables

```json
{"title":"News & events"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Output "= title"
```

</details>

HTML

```html
<div>News &amp; events</div>
```

A space before `=` turns the rest of the line into literal text.

Haml

```haml
%p = total
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "= total"
```

</details>

HTML

```html
<p>= total</p>
```

### HTML escaping

By default, `=` escapes HTML characters in the value. The ampersand becomes `&amp;`.

Haml

```haml
%p= greeting
```

Local variables

```json
{"greeting":"A & B"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Output "= greeting"
```

</details>

HTML

```html
<p>A &amp; B</p>
```

Use `&=` to request escaping explicitly.

Haml

```haml
&= title
```

Local variables

```json
{"title":"Books & games"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "&= title"
```

</details>

HTML

```html
Books &amp; games
```

Use `!=` to insert trusted HTML verbatim. Untrusted values can introduce markup or scripts.

Haml

```haml
!= title
```

Local variables

```json
{"title":"Books & games"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "!= title"
```

</details>

HTML

```html
Books & games
```

With `&=` after the tag, the ampersand becomes an entity.

Haml

```haml
%p&= title
```

Local variables

```json
{"title":"News & events"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Output "&= title"
```

</details>

HTML

```html
<p>News &amp; events</p>
```

Switching to `!=` keeps the ampersand as written.

Haml

```haml
%p!= title
```

Local variables

```json
{"title":"News & events"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Output "!= title"
```

</details>

HTML

```html
<p>News & events</p>
```

Escaping also applies to quotes and angle brackets in a Ruby string literal.

Haml

```haml
= "'>\""
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "= \"'>\\\"\""
```

</details>

HTML

```html
&#39;&gt;&quot;
```

In a view, render a visitor-supplied title with escaping enabled. The browser displays the angle brackets as text.

Haml

```haml
%h1= title
```

Local variables

```json
{"title":"A <draft> & notes"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "h1"
    Output "= title"
```

</details>

HTML

```html
<h1>A &lt;draft&gt; &amp; notes</h1>
```

### Interpolating text

Use `==` to treat the rest of a line as interpolated text. Plain words need no Ruby string quotes.

Haml

```haml
== Hello
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Text "Hello"
```

</details>

HTML

```html
Hello
```

The same form works after a tag.

Haml

```haml
%p== Hello
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "Hello"
```

</details>

HTML

```html
<p>Hello</p>
```

Embed a Ruby expression in text with `#{...}`. Here the angle brackets in the name are escaped.

Haml

```haml
%p Hello #{name}
```

Local variables

```json
{"name":"<Ruby>"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    InterpolatedText "Hello \#{name}"
      Interpolation "\#{name}"
```

</details>

HTML

```html
<p>Hello &lt;Ruby&gt;</p>
```

An expression can begin a line.

Haml

```haml
#{greeting} Ruby
```

Local variables

```json
{"greeting":"Hello"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  InterpolatedText "\#{greeting} Ruby"
    Interpolation "\#{greeting}"
```

</details>

HTML

```html
Hello Ruby
```

Each expression in a line is evaluated separately.

Haml

```haml
%p #{name} has #{count} messages.
```

Local variables

```json
{"name":"Ada","count":3}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    InterpolatedText "\#{name} has \#{count} messages."
      Interpolation "\#{name}"
      Interpolation "\#{count}"
```

</details>

HTML

```html
<p>Ada has 3 messages.</p>
```

### Literal interpolation markers

Inside text, put a backslash before `#{` to keep the marker and its contents literal.

Haml

```haml
%p Hello \#{name}
```

Local variables

```json
{"name":"Ada"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    InterpolatedText "Hello \\\#{name}"
```

</details>

HTML

```html
<p>Hello #{name}</p>
```

At the very start of a line, the backslash instead introduces a plain text line. Interpolation still takes place.

Haml

```haml
\#{greeting}
```

Local variables

```json
{"greeting":"Hello"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  InterpolatedText "\#{greeting}"
    Interpolation "\#{greeting}"
```

</details>

HTML

```html
Hello
```

### Interpolation in attributes

A quoted HTML-style attribute can contain expressions. The result is escaped for use in HTML.

Haml

```haml
%p(title="Hi #{name}")
```

Local variables

```json
{"name":"<&"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    HtmlAttributes "(title=\"Hi \#{name}\")"
      HtmlAttribute "title"
        InterpolatedString "\"Hi \#{name}\""
          Interpolation "\#{name}"
```

</details>

HTML

```html
<p title="Hi &lt;&amp;"></p>
```

Single quotes behave differently across the two attribute forms. The parenthesized title interpolates the name, while the Ruby string in the hash keeps the marker.

Haml

```haml
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

Local variables

```json
{"name":"Alice"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(title='Hi \#{name}')"
      HtmlAttribute "title"
        InterpolatedString "'Hi \#{name}'"
          Interpolation "\#{name}"
    HashAttributes "{alt: 'Hi \#{name}'}"
```

</details>

HTML

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

Backslashes let you distinguish a literal marker from a backslash followed by an expression.

Haml

```haml
%a(title='あ "Hi" it\'s \#{name} \\#{name} &')
```

Local variables

```json
{"name":"<"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HtmlAttributes "(title='あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &')"
      HtmlAttribute "title"
        InterpolatedString "'あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &'"
          Interpolation "\#{name}"
```

</details>

HTML

```html
<a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
```

## Control flow

Use `-` to run code silently and `=` to print the result. Indentation defines the body of a Ruby block. In a Rails view, keep the choice of what to display here and prepare the data in a controller or helper.

### Running Ruby without output

Start a line with `-` to evaluate Ruby without inserting its return value into the HTML.

Haml

```haml
- greeting
```

Local variables

```json
{"greeting":"Hello"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- greeting"
```

</details>

HTML

```html
```

### Choosing a branch

Indent the content of each branch. Align `elsif` and `else` with `if`. Haml closes the conditional when the indentation returns to the outer level.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- if score >= 90"
    Text "Excellent"
  Control "- elsif score >= 60"
    Text "Pass"
  Control "- else"
    Text "Try again"
```

</details>

HTML

```html
Pass
```

Use `unless` to render content when the condition is false.

Haml

```haml
- unless signed_in
  %a(href="/login") Sign in
```

Local variables

```json
{"signed_in":false}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- unless signed_in"
    Tag "a"
      HtmlAttributes "(href=\"/login\")"
        HtmlAttribute "href"
          String "\"/login\""
      Text "Sign in"
```

</details>

HTML

```html
<a href="/login">Sign in</a>
```

With `case`, align each `when` with the opening line and indent its content.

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

<details>
<summary>Syntax tree</summary>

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

</details>

HTML

```html
Live
```

### Iteration

Indent a template under `each` to render it once per item.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "ul"
    Control "- fruits.each do |fruit|"
      Tag "li"
        Output "= fruit"
```

</details>

HTML

```html
<ul>
<li>Apple</li>
<li>Pear</li>
</ul>
```

The block parameter can supply both an attribute and the element text. Haml escapes the value in both places.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "ul"
    Control "- items.each do |item|"
      Tag "li"
        Class ".row"
        HashAttributes "{title: item}"
        Output "= item"
```

</details>

HTML

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

A collection view can show an empty state instead of an empty list. Here the list branch never runs.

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

<details>
<summary>Syntax tree</summary>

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

</details>

HTML

```html
<p>No posts yet.</p>
```

### Empty branches

A line aligned with `else` is outside the branch. Here `b` follows the entire conditional.

Haml

```haml
- if false
  a
- else
b
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- if false"
    Text "a"
  Control "- else"
  Text "b"
```

</details>

HTML

```html
b
```

### Returning a block value

An output expression beginning with `=` can take a block. Here the block handles an exception, and `times` returns `1`. The paragraph follows the block.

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

<details>
<summary>Syntax tree</summary>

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

</details>

HTML

```html
1<p>after</p>
```

## Whitespace

Use `>` for whitespace outside a tag and `<` for whitespace inside it. Put the marker after the tag name, shortcuts and attributes, before the output operator. These markers affect the generated HTML, even when a browser would collapse the whitespace on screen.

### Whitespace around an element

By default, these three sibling elements render on separate lines.

Haml

```haml
%span Hello
%strong Ruby
%span !
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "span"
    Text "Hello"
  Tag "strong"
    Text "Ruby"
  Tag "span"
    Text "!"
```

</details>

HTML

```html
<span>Hello</span>
<strong>Ruby</strong>
<span>!</span>
```

Append `>` to the middle tag to remove whitespace immediately before and after it.

Haml

```haml
%span Hello
%strong> Ruby
%span !
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "span"
    Text "Hello"
  Tag "strong"
    Text "Ruby"
  Tag "span"
    Text "!"
```

</details>

HTML

```html
<span>Hello</span><strong>Ruby</strong><span>!</span>
```

To attach punctuation to a link, trim around it. This also removes the newline before the link, so the preceding text here ends with an opening parenthesis.

Haml

```haml
Read (
%a(href="/docs")> the guide
).
```

<details>
<summary>Syntax tree</summary>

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

</details>

HTML

```html
Read (<a href="/docs">the guide</a>).
```

### Whitespace inside an element

With nested text, the opening and closing tags normally occupy their own lines.

Haml

```haml
%p
  Hello
  Ruby
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "Hello"
    Text "Ruby"
```

</details>

HTML

```html
<p>
Hello
Ruby
</p>
```

Append `<` to trim whitespace just inside the tags. The newline between the two text lines remains.

Haml

```haml
%p<
  Hello
  Ruby
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "Hello"
    Text "Ruby"
```

</details>

HTML

```html
<p>Hello
Ruby</p>
```

Combine the two markers as `<>` to trim both sides of the tags, including the final newline.

Haml

```haml
%p<>
  = greeting
```

Local variables

```json
{"greeting":"Hello"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Output "= greeting"
```

</details>

HTML (no trailing newline)

```html
<p>Hello</p>
```

With interpolated text, pay attention to which lines join. Here the exclamation mark touches the following word.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Text "hello"
    InterpolatedText "\#{name}!"
      Interpolation "\#{name}"
    Text "world"
```

</details>

HTML

```html
<div>hello
Ruby!world</div>
```

### Preserving line breaks

The `~` operator handles whitespace in preformatted output. Escaping still applies here, so the browser receives the `pre` tags as text.

Haml

```haml
~ snippet
```

Local variables

```json
{"snippet":"<pre>first\nsecond</pre>"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "~ snippet"
```

</details>

HTML

```html
&lt;pre&gt;first
second&lt;/pre&gt;
```

Inside `code`, the text keeps its internal newline without extra newlines at the edges.

Haml

```haml
%code
  a
  b
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "code"
    Text "a"
    Text "b"
```

</details>

HTML

```html
<code>a
b</code>
```

To see what `~` preserves, compare these two outputs with the same trusted HTML string. Escaping is off only to keep the `pre` element intact. Never use this setting for untrusted input.

With `=` the newline inside the element remains a literal newline.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "= snippet"
```

</details>

HTML

```html
<pre>first
second</pre>
```

With `~` the newline inside `pre` becomes a character reference. The source now fits on one line.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "~ snippet"
```

</details>

HTML

```html
<pre>first&#x000A;second</pre>
```

### Whitespace at branch boundaries

A `>` after a conditional can trim the newline produced by the selected branch.

Haml

```haml
- if true
  a
- else
  b
%br>
c
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- if true"
    Text "a"
  Control "- else"
    Text "b"
  Tag "br"
  Text "c"
```

</details>

HTML

```html
a<br>c
```

A trim marker in a skipped branch has no effect on the selected branch.

Haml

```haml
- if true
  A
- else
  %b> B
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- if true"
    Text "A"
  Control "- else"
    Tag "b"
      Text "B"
```

</details>

HTML

```html
A
```

Inside a tag marked with `<`, the final branch can meet the next text directly.

Haml

```haml
%span<
  - if false
    A
  - else
    B
  C
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "span"
    Control "- if false"
      Text "A"
    Control "- else"
      Text "B"
    Text "C"
```

</details>

HTML

```html
<span>BC</span>
```

### Preformatted content

Inside `pre`, a branch can change which lines touch. Here `B` and `C` share a line.

Haml

```haml
%pre
  A
  - if true
    B
  C
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "pre"
    Text "A"
    Control "- if true"
      Text "B"
    Text "C"
```

</details>

HTML

```html
<pre>A
BC</pre>
```

In this `textarea`, the empty alternative leaves a newline before `C`.

Haml

```haml
%textarea
  - if true
    B
  - else
    -# empty
  C
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "textarea"
    Control "- if true"
      Text "B"
    Control "- else"
      HamlComment "-# empty"
    Text "C"
```

</details>

HTML

```html
<textarea>B
C</textarea>
```

With nested conditions, only the selected branches supply text.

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

<details>
<summary>Syntax tree</summary>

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

</details>

HTML

```html
<pre>B
C</pre>
```

### Repeated content

Inside `pre`, the two iterations below produce adjacent elements.

Haml

```haml
%pre
  - 2.times do
    %i B
  C
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "pre"
    Control "- 2.times do"
      Tag "i"
        Text "B"
    Text "C"
```

</details>

HTML

```html
<pre><i>B</i><i>B</i>C</pre>
```

When the loop runs zero times, the surrounding text keeps its line break.

Haml

```haml
%pre
  A
  - 0.times do
    B
  C
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "pre"
    Text "A"
    Control "- 0.times do"
      Text "B"
    Text "C"
```

</details>

HTML

```html
<pre>A
C</pre>
```

## Multiline expressions

A newline normally ends a Haml statement. Use a continuation marker to join lines of text or Ruby. Inside an attribute hash, a comma can already signal that another pair follows.

### Joining lines with a pipe

End each line to be joined with a space and `|`, including the last one. Here the words form one paragraph.

Haml

```haml
%p a |
  b |
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "a |\n  b |"
```

</details>

HTML

```html
<p>a b</p>
```

The same convention can continue a Ruby expression. The following output line reads the completed assignment.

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

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- total = subtotal + tax"
  Output "= total"
```

</details>

HTML

```html
12
```

The first unmarked line begins separate content. The quotes around `d` are literal text.

Haml

```haml
= 'a' +  |
  'b' + |
  'c' |
'd'
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Output "= 'a' +  'b' + 'c'"
  Text "'d'"
```

</details>

HTML

```html
abc
'd'
```

A pipe attached to a word is literal. The pipes around `x` belong to the Ruby block parameter list.

Haml

```haml
a|
- [1].each do |x |
  = x
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Text "a|"
  Control "- [1].each do |x |"
    Output "= x"
```

</details>

HTML

```html
a|
1
```

### Multiline attributes

A quoted Ruby string in an attribute hash can contain a newline. The rendered value keeps the newline but drops the indentation here.

Haml

```haml
%div{title: "hello
  world #{name}"}
```

Local variables

```json
{"name":"<&"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    HashAttributes "{title: \"hello\n  world \#{name}\"}"
```

</details>

HTML

```html
<div title="hello
world &lt;&amp;"></div>
```

You can also join the lines of the whole attribute hash with pipes. The next tag remains a sibling.

Haml

```haml
%input{ |
  type: "checkbox" |
} |
%hr
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "input"
    HashAttributes "{ |\n  type: \"checkbox\" |\n}"
  Tag "hr"
```

</details>

HTML

```html
<input type="checkbox">
<hr>
```

A pipe inside a Ruby block can close the parameter list or act as the bitwise OR operator. Here `1 | 2` evaluates to `3`.

Hamli accepts this block parameter list. Haml 7.5.2 raises a Ruby syntax error.

Haml

```haml
%p{title: [1].map { |x |
  x |
  2 }.first || 0}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    HashAttributes "{title: [1].map { |x |\n  x |\n  2 }.first || 0}"
```

</details>

HTML

```html
<p title="3"></p>
```

For a long Rails link, split a hash after a comma. Keep the label after the closing brace.

Haml

```haml
%a{href: path,
   title: description} Account
```

Local variables

```json
{"path":"/account","description":"Manage your profile"}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "a"
    HashAttributes "{href: path,\n   title: description}"
    Text "Account"
```

</details>

HTML

```html
<a href="/account" title="Manage your profile">Account</a>
```

### Line numbers after a continuation

The next expression sees its original source line number, even when the attributes above it span multiple lines.

Haml

```haml
- if true
  %p{a: 1 + 1,
    b: 2 + 2}
  = __LINE__
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Control "- if true"
    Tag "p"
      HashAttributes "{a: 1 + 1,\n    b: 2 + 2}"
    Output "= __LINE__"
```

</details>

HTML

```html
<p a="2" b="4"></p>
4
```

## Filters

A filter takes the indented lines below its name as a single input. Return to the original indentation to resume Haml. Some filters delegate to another template engine and need the corresponding gem.

### Plain and escaped text

Start a filter with `:` and indent its input. The `:plain` filter keeps the Haml tag marker as text.

Haml

```haml
:plain
  %p This is text
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "plain"
```

</details>

HTML

```html
%p This is text
```

The `:escaped` filter converts HTML characters to entities.

Haml

```haml
:escaped
  <strong>News & events</strong>
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "escaped"
```

</details>

HTML

```html
&lt;strong&gt;News &amp; events&lt;/strong&gt;
```

Use `:preserve` when a block of text needs to retain line breaks as character references.

Haml

```haml
:preserve
  First line
  Second line
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "preserve"
```

</details>

HTML

```html
First line&#x000A;Second line&#x000A;
```

### JavaScript, CSS and CDATA

The `:javascript` filter wraps its content in a script element.

Haml

```haml
:javascript
  showMenu();
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "javascript"
```

</details>

HTML

```html
<script>
  showMenu();
</script>
```

Use `:css` for an inline style element.

Haml

```haml
:css
  .notice { color: green; }
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "css"
```

</details>

HTML

```html
<style>
  .notice { color: green; }
</style>
```

Use `:cdata` to wrap text in a CDATA section.

Haml

```haml
:cdata
  score < 10
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "cdata"
```

</details>

HTML

```html
<![CDATA[
    score < 10
]]>
```

### ERB and Ruby

The `:erb` filter renders an embedded ERB template.

Haml

```haml
:erb
  <p><%= 2 + 3 %></p>
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "erb"
```

</details>

HTML

```html
<p>5</p>

```

The `:ruby` filter runs statements without printing their return values. Assignments remain visible after the filter.

Haml

```haml
:ruby
  x = 42
  line = __LINE__
= x
= line
= __LINE__
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "ruby"
  Output "= x"
  Output "= line"
  Output "= __LINE__"
```

</details>

HTML

```html
42
3
6
```

### Indentation in filters

When a filter is nested inside a tag, its content can have indentation of its own.

Haml

```haml
%div
  :javascript
    if (ok) {
      run();
    }
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "div"
    Filter "javascript"
```

</details>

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

Each filter has its own indentation. Spaces inside a JavaScript template literal can affect the resulting string.

Haml

```haml
:javascript
 void 0;
:javascript
   const text = `a
   b`;
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "javascript"
  Filter "javascript"
```

</details>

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

A Ruby expression inside a JavaScript filter can span several lines.

Haml

```haml
:javascript
  x = #{[1,
    2].size};
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "javascript"
    Interpolation "\#{[1,\n    2].size}"
```

</details>

HTML

```html
<script>
  x = 2;
</script>
```

The escaped filter also escapes characters produced by interpolation.

Haml

```haml
:escaped
  <#{[1,
    2].join('&')}>
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "escaped"
    Interpolation "\#{[1,\n    2].join('&')}"
```

</details>

HTML

```html
&lt;1&amp;2&gt;
```

A backslash can keep one marker literal while the next expression is evaluated.

Haml

```haml
:plain
  \#{1} #{1}
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "plain"
    Interpolation "\#{1}"
```

</details>

HTML

```html
#{1} 1

```

### Line numbers in filters

Inside a multiline expression, `__LINE__` refers to the source line where it appears.

Haml

```haml
:plain
  a#{1 +
    __LINE__}b
= __LINE__
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "plain"
    Interpolation "\#{1 +\n    __LINE__}"
  Output "= __LINE__"
```

</details>

HTML

```html
a4b

4
```

Blank lines before a filter expression count toward its source position.

Hamli reports the original line numbers inside the filters. Haml 7.5.2 reports 1 and 5 instead of 3 and 6.

Haml

```haml
:preserve

  #{__LINE__}
:javascript

  #{__LINE__}
= __LINE__
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "preserve"
    Interpolation "\#{__LINE__}"
  Filter "javascript"
    Interpolation "\#{__LINE__}"
  Output "= __LINE__"
```

</details>

HTML

```html
3&#x000A;
<script>
  6
</script>
7
```

### Empty filters and the next line

The unindented Ruby expression after an empty filter belongs to the surrounding template.

Haml

```haml
:plain
= { :a => "Bar",      |
    :b => "Baz" }[:a] |
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "plain"
  Output "= { :a => \"Bar\",      :b => \"Baz\" }[:a]"
```

</details>

HTML

```html

Bar
```

Inside `pre`, an empty plain filter leaves a visible blank line.

Haml

```haml
%pre
  Foo
  :plain
  Bar
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "pre"
    Text "Foo"
    Filter "plain"
    Text "Bar"
```

</details>

HTML

```html
<pre>Foo

Bar</pre>
```

The first line after a filter resumes normal Haml evaluation. Here it prints the line number saved inside the Ruby filter, followed by the current line number.

Haml

```haml
:ruby
  line = __LINE__
= line
= __LINE__
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Filter "ruby"
  Output "= line"
  Output "= __LINE__"
```

</details>

HTML

```html
2
4
```

## Syntax errors

Check indentation first, then look for an opening delimiter on the preceding lines. The messages in this chapter come from Hamli. Other engines may report the same mistake at a different stage.

### Indentation

Start the first line at the left margin. Keep indentation consistent throughout a template.

Haml

```haml
  %p Hello
```

Parse errors

```text
unexpected indentation
```

The first indented line establishes the size of a step. A child cannot skip a step.

Haml

```haml
%main
  %article
      %p Hello
```

Parse errors

```text
unexpected indentation
```

When returning to an outer level, line up with an earlier indentation.

Haml

```haml
%main
    %article
  %footer
```

Parse errors

```text
unexpected indentation
```

### Conflicting content

Choose either inline content or indented children for a tag. The paragraph below supplies both.

Haml

```haml
%p Hello
  %strong Ruby
```

Parse errors

```text
unexpected indentation
```

Move `Hello` onto its own line at the same indentation as `%strong` to keep both children.

Haml

```haml
%p
  Hello
  %strong Ruby
```

<details>
<summary>Syntax tree</summary>

```text
Document
  Tag "p"
    Text "Hello"
    Tag "strong"
      Text "Ruby"
```

</details>

HTML

```html
<p>
Hello
<strong>Ruby</strong>
</p>
```

A tag explicitly closed with `/` cannot take inline content.

Haml

```haml
%br/ Hello
```

Parse errors

```text
self-closing tag cannot have content
```

It cannot have indented children either.

Haml

```haml
%br/
  Hello
```

Parse errors

```text
unexpected indentation
```

A simple output expression cannot introduce an indented block on its own.

Hamli rejects the nested tag during parsing. Haml 7.5.2 generates Ruby that raises a `SyntaxError`.

Haml

```haml
= title
  %span More
```

Parse errors

```text
cannot nest content under an output expression
```

### Missing shortcut names

An ID shortcut needs a name after `#`.

Haml

```haml
%article#
```

Parse errors

```text
unsupported syntax
```

A class shortcut likewise needs a name after the dot.

Haml

```haml
%article.
```

Parse errors

```text
unsupported syntax
```

### Incomplete attributes

Close a Ruby attribute hash with `}`.

Haml

```haml
%a{href: "/help"
```

Parse errors

```text
unclosed attribute hash
```

Close a parenthesized attribute list with `)`.

Hamli reports the missing closing parenthesis. Haml 7.5.2 renders `<a href="/help">-#</a>` instead.

Haml

```haml
%a(href="/help"
```

Parse errors

```text
unclosed attribute list
```

A bare attribute can stand alone, but an equals sign requires a value.

Haml

```haml
%a(href=)
```

Parse errors

```text
invalid attribute list
```

### Unclosed expressions

Close an object reference with `]`.

Haml

```haml
%p[user
```

Parse errors

```text
unclosed object reference
```

Close the expression inside an interpolation with `}`.

Hamli reports the missing closing brace. Haml 7.5.2 raises a `NoMethodError`.

Haml

```haml
%p Hello #{name
```

Parse errors

```text
unclosed interpolation
```

### Unmatched control lines

Align `else` with its opening `if` or `unless`. Without an opening branch, Haml cannot attach the alternative.

Haml

```haml
- else
  %p Missing
```

Parse errors

```text
unexpected else
```

Indentation already closes the conditional. An explicit Ruby `end` is redundant and causes a parse error.

Haml

```haml
- if true
  %p Hello
- end
```

Parse errors

```text
explicit end
```
