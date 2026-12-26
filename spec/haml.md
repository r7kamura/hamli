# Haml

Each example shows a template and its rendered HTML or the errors reported by the parser.
Each valid example includes the syntax tree produced by Hamli.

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

### A div

#### Haml

```haml
%div
```

#### Syntax tree

```text
Document
  Tag "div"
```

#### HTML

```html
<div></div>
```

### Inline text

#### Haml

```haml
%div Hello world
```

#### Syntax tree

```text
Document
  Tag "div"
    Text "Hello world"
```

#### HTML

```html
<div>Hello world</div>
```

### Nested divs

#### Haml

```haml
%div
  %div
```

#### Syntax tree

```text
Document
  Tag "div"
    Tag "div"
```

#### HTML

```html
<div>
<div></div>
</div>
```

### Nested tags

#### Haml

```haml
%article
  %h2 Hello
```

#### Syntax tree

```text
Document
  Tag "article"
    Tag "h2"
      Text "Hello"
```

#### HTML

```html
<article>
<h2>Hello</h2>
</article>
```

### An automatically closed line break

#### Haml

```haml
%br
```

#### Syntax tree

```text
Document
  Tag "br"
```

#### HTML

```html
<br>
```

### An explicit slash on a void element

#### Haml

```haml
%br/
```

#### Syntax tree

```text
Document
  Tag "br"
```

#### HTML

```html
<br>
```

### An automatically closed image

#### Haml

```haml
%img(src="/logo.png" alt="Logo")
```

#### Syntax tree

```text
Document
  Tag "img"
    HtmlAttributes "(src=\"/logo.png\" alt=\"Logo\")"
      HtmlAttribute "src"
        String "\"/logo.png\""
      HtmlAttribute "alt"
        String "\"Logo\""
```

#### HTML

```html
<img alt="Logo" src="/logo.png">
```

### A custom element

#### Haml

```haml
%turbo-frame#notifications
```

#### Syntax tree

```text
Document
  Tag "turbo-frame"
    Id "#notifications"
```

#### HTML

```html
<turbo-frame id="notifications"></turbo-frame>
```

### A namespaced element

#### Haml

```haml
%svg:path
```

#### Syntax tree

```text
Document
  Tag "svg:path"
```

#### HTML

```html
<svg:path></svg:path>
```

### A mixed-case element name

#### Haml

```haml
%linearGradient
```

#### Syntax tree

```text
Document
  Tag "linearGradient"
```

#### HTML

```html
<linearGradient></linearGradient>
```

### The default doctype

#### Haml

```haml
!!!
```

#### Syntax tree

```text
Document
  Doctype "!!!"
```

#### HTML

```html
<!DOCTYPE html>
```

### An HTML5 doctype

#### Haml

```haml
!!! 5
```

#### Syntax tree

```text
Document
  Doctype "!!! 5"
```

#### HTML

```html
<!DOCTYPE html>
```

## Text and comments

### Plain text

#### Haml

```haml
Hello
```

#### Syntax tree

```text
Document
  Text "Hello"
```

#### HTML

```html
Hello
```

### A slash in inline text

#### Haml

```haml
%p /docs
```

#### Syntax tree

```text
Document
  Tag "p"
    Text "/docs"
```

#### HTML

```html
<p>/docs</p>
```

### Escaping a leading percent sign

#### Haml

```haml
\%article
```

#### Syntax tree

```text
Document
  Text "%article"
```

#### HTML

```html
%article
```

### Escaping a leading equals sign

#### Haml

```haml
\= total
```

#### Syntax tree

```text
Document
  Text "= total"
```

#### HTML

```html
= total
```

### Escaping a leading hyphen

#### Haml

```haml
\- Draft
```

#### Syntax tree

```text
Document
  Text "- Draft"
```

#### HTML

```html
- Draft
```

### An inline HTML comment

#### Haml

```haml
/ Main navigation
```

#### Syntax tree

```text
Document
  HtmlComment "/ Main navigation"
```

#### HTML

```html
<!-- Main navigation -->
```

### A nested tag

#### Haml

```haml
/
  %div Preview
```

#### Syntax tree

```text
Document
  HtmlComment "/"
    Tag "div"
      Text "Preview"
```

#### HTML

```html
<!--
<div>Preview</div>
-->
```

### A conditional comment

#### Haml

```haml
/[if IE]
  %div Legacy browser
```

#### Syntax tree

```text
Document
  HtmlComment "/[if IE]"
    Tag "div"
      Text "Legacy browser"
```

#### HTML

```html
<!--[if IE]>
<div>Legacy browser</div>
<![endif]-->
```

### An inline Haml comment

#### Haml

```haml
-# Internal note
```

#### Syntax tree

```text
Document
  HamlComment "-# Internal note"
```

#### HTML

```html
```

### A nested Haml comment

#### Haml

```haml
%div
  -# Hidden note
```

#### Syntax tree

```text
Document
  Tag "div"
    HamlComment "-# Hidden note"
```

#### HTML

```html
<div>
</div>
```

### An indented Haml comment

#### Haml

```haml
-#
  Draft
    Not published
```

#### Syntax tree

```text
Document
  HamlComment "-#\n  Draft\n    Not published"
```

#### HTML

```html
```

## Classes and IDs

### An implicit div and class

#### Haml

```haml
.card
```

#### Syntax tree

```text
Document
  Tag "div"
    Class ".card"
```

#### HTML

```html
<div class="card"></div>
```

### An implicit div and id

#### Haml

```haml
#navigation
```

#### Syntax tree

```text
Document
  Tag "div"
    Id "#navigation"
```

#### HTML

```html
<div id="navigation"></div>
```

### Implicit div

#### Haml

```haml
.notice Hello
```

#### Syntax tree

```text
Document
  Tag "div"
    Class ".notice"
    Text "Hello"
```

#### HTML

```html
<div class="notice">Hello</div>
```

### Class and id shortcuts

#### Haml

```haml
.card#featured
```

#### Syntax tree

```text
Document
  Tag "div"
    Class ".card"
    Id "#featured"
```

#### HTML

```html
<div class="card" id="featured"></div>
```

### Multiple class shortcuts

#### Haml

```haml
%article.card.featured
```

#### Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    Class ".featured"
```

#### HTML

```html
<article class="card featured"></article>
```

### An ID before class shortcuts

#### Haml

```haml
%article#main.card.featured
```

#### Syntax tree

```text
Document
  Tag "article"
    Id "#main"
    Class ".card"
    Class ".featured"
```

#### HTML

```html
<article class="card featured" id="main"></article>
```

### An ID after class shortcuts

#### Haml

```haml
%article.card.featured#main
```

#### Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    Class ".featured"
    Id "#main"
```

#### HTML

```html
<article class="card featured" id="main"></article>
```

### Repeated ID shortcuts

#### Haml

```haml
%article#draft#published
```

#### Syntax tree

```text
Document
  Tag "article"
    Id "#draft"
    Id "#published"
```

#### HTML

```html
<article id="published"></article>
```

### Repeated class shortcuts

#### Haml

```haml
%article.card.card
```

#### Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    Class ".card"
```

#### HTML

```html
<article class="card card"></article>
```

## Attributes

### A quoted attribute

#### Haml

```haml
%a(href="/docs")
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

#### HTML

```html
<a href="/docs"></a>
```

### Single quotes around HTML attribute values

#### Haml

```haml
%a(href="/docs")
```

#### Options

```json
{"attr_quote":"'"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

#### HTML

```html
<a href='/docs'></a>
```

### A local variable attribute

#### Haml

```haml
%a(href=url)
```

#### Local variables

```json
{"url":"/docs"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url)"
      HtmlAttribute "href"
        RubyExpression "url"
```

#### HTML

```html
<a href="/docs"></a>
```

### Two HTML attributes

#### Haml

```haml
%a(href=url title=label)
```

#### Local variables

```json
{"url":"/docs","label":"Documentation"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

#### HTML

```html
<a href="/docs" title="Documentation"></a>
```

### Multiline HTML attributes

#### Haml

```haml
%a(href=url
   title=label)
```

#### Local variables

```json
{"url":"/docs","label":"Documentation"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url\n   title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

#### HTML

```html
<a href="/docs" title="Documentation"></a>
```

### A hash attribute

#### Haml

```haml
%a{ :href => url }
```

#### Local variables

```json
{"url":"/docs"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{ :href => url }"
```

#### HTML

```html
<a href="/docs"></a>
```

### A multiline attribute hash

#### Haml

```haml
%a{ :href => url,
    :title => label }
```

#### Local variables

```json
{"url":"/docs","label":"Documentation"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{ :href => url,\n    :title => label }"
```

#### HTML

```html
<a href="/docs" title="Documentation"></a>
```

### A Ruby hash next to HTML attributes

#### Haml

```haml
%a(href="/help"){title: "Read the guide"} Help
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/help\")"
      HtmlAttribute "href"
        String "\"/help\""
    HashAttributes "{title: \"Read the guide\"}"
    Text "Help"
```

#### HTML

```html
<a href="/help" title="Read the guide">Help</a>
```

### An attribute name starting with a hash

#### Haml

```haml
%p(#foo=name)
```

#### Local variables

```json
{"name":"<&"}
```

#### Syntax tree

```text
Document
  Tag "p"
    HtmlAttributes "(#foo=name)"
      HtmlAttribute "#foo"
        RubyExpression "name"
```

#### HTML

```html
<p #foo="&lt;&amp;"></p>
```

### A closing brace inside a quoted attribute

#### Haml

```haml
%div(@click.stop="}")
```

#### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(@click.stop=\"}\")"
      HtmlAttribute "@click.stop"
        String "\"}\""
```

#### HTML

```html
<div @click.stop="}"></div>
```

### A duplicated attribute name

#### Haml

```haml
%a{'aria-a': 2, aria: {a: 1}}
```

#### Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{'aria-a': 2, aria: {a: 1}}"
```

#### HTML

```html
<a aria-a="1" aria-a="2"></a>
```

### A local named like an internal variable

#### Haml

```haml
- _hamli_attribute_0 = 'en'
%a{title: name, lang: _hamli_attribute_0}
= _hamli_attribute_0
```

#### Local variables

```json
{"name":"x"}
```

#### Syntax tree

```text
Document
  Control "- _hamli_attribute_0 = 'en'"
  Tag "a"
    HashAttributes "{title: name, lang: _hamli_attribute_0}"
  Output "= _hamli_attribute_0"
```

#### HTML

```html
<a lang="en" title="x"></a>
en
```

## Attribute values

### A boolean HTML attribute

#### Haml

```haml
%div(custom)
```

#### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(custom)"
      HtmlAttribute "custom"
```

#### HTML

```html
<div custom="true"></div>
```

### A disabled button

#### Haml

```haml
%button(disabled)
```

#### Syntax tree

```text
Document
  Tag "button"
    HtmlAttributes "(disabled)"
      HtmlAttribute "disabled"
```

#### HTML

```html
<button disabled></button>
```

### A boolean attribute controlled by a local

#### Haml

```haml
%input(checked=selected)
```

#### Local variables

```json
{"selected":true}
```

#### Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(checked=selected)"
      HtmlAttribute "checked"
        RubyExpression "selected"
```

#### HTML

```html
<input checked>
```

### A checked checkbox

#### Haml

```haml
%input(type="checkbox" checked=true)
```

#### Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(type=\"checkbox\" checked=true)"
      HtmlAttribute "type"
        String "\"checkbox\""
      HtmlAttribute "checked"
        RubyExpression "true"
```

#### HTML

```html
<input checked type="checkbox">
```

### An unchecked checkbox

#### Haml

```haml
%input(type="checkbox" checked=false)
```

#### Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(type=\"checkbox\" checked=false)"
      HtmlAttribute "type"
        String "\"checkbox\""
      HtmlAttribute "checked"
        RubyExpression "false"
```

#### HTML

```html
<input type="checkbox">
```

### False boolean and ordinary attributes

#### Haml

```haml
%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
```

#### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}"
```

#### HTML

```html
<div custom="false" nomodule="false"></div>
```

### A nested attribute hash

#### Haml

```haml
%div{ :data => { key => value } }
```

#### Local variables

```json
{"key":"theme","value":"dark"}
```

#### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ :data => { key => value } }"
```

#### HTML

```html
<div data-theme="dark"></div>
```

### Nested data attributes

#### Haml

```haml
%button{data: {dialog: {target: "help"}}} Help
```

#### Syntax tree

```text
Document
  Tag "button"
    HashAttributes "{data: {dialog: {target: \"help\"}}}"
    Text "Help"
```

#### HTML

```html
<button data-dialog-target="help">Help</button>
```

### False in data and ARIA attributes

#### Haml

```haml
%button{aria: {expanded: false}, data: {loading: false}} Details
```

#### Syntax tree

```text
Document
  Tag "button"
    HashAttributes "{aria: {expanded: false}, data: {loading: false}}"
    Text "Details"
```

#### HTML

```html
<button>Details</button>
```

### Overlapping id and data names

#### Haml

```haml
%p{id: 'k', data: {a: value, a_b: 1}}
```

#### Local variables

```json
{"value":"x"}
```

#### Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{id: 'k', data: {a: value, a_b: 1}}"
```

#### HTML

```html
<p data-a="x" data-a-b="1" id="k"></p>
```

## Attribute merging and object references

### A class shortcut and an HTML class attribute

#### Haml

```haml
%article.card(class="featured")
```

#### Syntax tree

```text
Document
  Tag "article"
    Class ".card"
    HtmlAttributes "(class=\"featured\")"
      HtmlAttribute "class"
        String "\"featured\""
```

#### HTML

```html
<article class="card featured"></article>
```

### An ID shortcut and a Ruby ID attribute

#### Haml

```haml
%article#post{id: 42}
```

#### Syntax tree

```text
Document
  Tag "article"
    Id "#post"
    HashAttributes "{id: 42}"
```

#### HTML

```html
<article id="post_42"></article>
```

### Class names from three sources

#### Haml

```haml
.card{class: ['featured', 'new']}(class="pinned")
```

#### Syntax tree

```text
Document
  Tag "div"
    Class ".card"
    HashAttributes "{class: ['featured', 'new']}"
    HtmlAttributes "(class=\"pinned\")"
      HtmlAttribute "class"
        String "\"pinned\""
```

#### HTML

```html
<div class="card pinned featured new"></div>
```

### Conditional class names

#### Haml

```haml
%article{class: ["card", featured && "featured"]}
```

#### Local variables

```json
{"featured":false}
```

#### Syntax tree

```text
Document
  Tag "article"
    HashAttributes "{class: [\"card\", featured && \"featured\"]}"
```

#### HTML

```html
<article class="card"></article>
```

### An ID built from an array

#### Haml

```haml
%article{id: ["post", number]}
```

#### Local variables

```json
{"number":42}
```

#### Syntax tree

```text
Document
  Tag "article"
    HashAttributes "{id: [\"post\", number]}"
```

#### HTML

```html
<article id="post_42"></article>
```

### False and nil class and id values

#### Haml

```haml
%p{class: false, id: nil}
```

#### Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{class: false, id: nil}"
```

#### HTML

```html
<p class="" id=""></p>
```

### Shorthand and computed attributes

#### Haml

```haml
.box{props}
```

#### Local variables

```json
{"props":{"class":["box","large"]}}
```

#### Syntax tree

```text
Document
  Tag "div"
    Class ".box"
    HashAttributes "{props}"
```

#### HTML

```html
<div class="box large"></div>
```

### An object reference

#### Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user]
```

#### Syntax tree

```text
Document
  Control "- user = Struct.new(:haml_object_ref, :id).new('user', 42)"
  Tag "div"
    ObjectReference "[user]"
```

#### HTML

```html
<div class="user" id="user_42"></div>
```

### A prefixed object reference

#### Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user, :author]
```

#### Syntax tree

```text
Document
  Control "- user = Struct.new(:haml_object_ref, :id).new('user', 42)"
  Tag "div"
    ObjectReference "[user, :author]"
```

#### HTML

```html
<div class="author_user" id="author_user_42"></div>
```

## Ruby output and interpolation

### A Ruby expression

#### Haml

```haml
= greeting
```

#### Local variables

```json
{"greeting":"Hello"}
```

#### Syntax tree

```text
Document
  Output "= greeting"
```

#### HTML

```html
Hello
```

### Inline Ruby output

#### Haml

```haml
%div= title
```

#### Local variables

```json
{"title":"News & events"}
```

#### Syntax tree

```text
Document
  Tag "div"
    Output "= title"
```

#### HTML

```html
<div>News &amp; events</div>
```

### A space before the equals sign

#### Haml

```haml
%p = total
```

#### Syntax tree

```text
Document
  Tag "p"
    Text "= total"
```

#### HTML

```html
<p>= total</p>
```

### Escaping a local variable

#### Haml

```haml
%p= greeting
```

#### Local variables

```json
{"greeting":"A & B"}
```

#### Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

#### HTML

```html
<p>A &amp; B</p>
```

### Escaped output

#### Haml

```haml
&= title
```

#### Local variables

```json
{"title":"Books & games"}
```

#### Syntax tree

```text
Document
  Output "&= title"
```

#### HTML

```html
Books &amp; games
```

### Unescaped output

#### Haml

```haml
!= title
```

#### Local variables

```json
{"title":"Books & games"}
```

#### Syntax tree

```text
Document
  Output "!= title"
```

#### HTML

```html
Books & games
```

### Escaped inline output

#### Haml

```haml
%p&= title
```

#### Local variables

```json
{"title":"News & events"}
```

#### Syntax tree

```text
Document
  Tag "p"
    Output "&= title"
```

#### HTML

```html
<p>News &amp; events</p>
```

### Unescaped inline output

#### Haml

```haml
%p!= title
```

#### Local variables

```json
{"title":"News & events"}
```

#### Syntax tree

```text
Document
  Tag "p"
    Output "!= title"
```

#### HTML

```html
<p>News & events</p>
```

### Quotes in a literal

#### Haml

```haml
= "'>\""
```

#### Syntax tree

```text
Document
  Output "= \"'>\\\"\""
```

#### HTML

```html
&#39;&gt;&quot;
```

### An explicit text marker

#### Haml

```haml
== Hello
```

#### Syntax tree

```text
Document
  Text "Hello"
```

#### HTML

```html
Hello
```

### Inline interpolated text

#### Haml

```haml
%p== Hello
```

#### Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
```

#### HTML

```html
<p>Hello</p>
```

### Interpolated text

#### Haml

```haml
%p Hello #{name}
```

#### Local variables

```json
{"name":"<Ruby>"}
```

#### Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "Hello \#{name}"
      Interpolation "\#{name}"
```

#### HTML

```html
<p>Hello &lt;Ruby&gt;</p>
```

### Interpolation followed by text

#### Haml

```haml
#{greeting} Ruby
```

#### Local variables

```json
{"greeting":"Hello"}
```

#### Syntax tree

```text
Document
  InterpolatedText "\#{greeting} Ruby"
    Interpolation "\#{greeting}"
```

#### HTML

```html
Hello Ruby
```

### Interpolating more than one expression

#### Haml

```haml
%p #{name} has #{count} messages.
```

#### Local variables

```json
{"name":"Ada","count":3}
```

#### Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "\#{name} has \#{count} messages."
      Interpolation "\#{name}"
      Interpolation "\#{count}"
```

#### HTML

```html
<p>Ada has 3 messages.</p>
```

### Keeping an interpolation literal

#### Haml

```haml
%p Hello \#{name}
```

#### Local variables

```json
{"name":"Ada"}
```

#### Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "Hello \\\#{name}"
```

#### HTML

```html
<p>Hello #{name}</p>
```

### Interpolation after a leading backslash

#### Haml

```haml
\#{greeting}
```

#### Local variables

```json
{"greeting":"Hello"}
```

#### Syntax tree

```text
Document
  InterpolatedText "\#{greeting}"
    Interpolation "\#{greeting}"
```

#### HTML

```html
Hello
```

### A dynamic HTML attribute

#### Haml

```haml
%p(title="Hi #{name}")
```

#### Local variables

```json
{"name":"<&"}
```

#### Syntax tree

```text
Document
  Tag "p"
    HtmlAttributes "(title=\"Hi \#{name}\")"
      HtmlAttribute "title"
        InterpolatedString "\"Hi \#{name}\""
          Interpolation "\#{name}"
```

#### HTML

```html
<p title="Hi &lt;&amp;"></p>
```

### Single-quoted attribute values

#### Haml

```haml
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

#### Local variables

```json
{"name":"Alice"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(title='Hi \#{name}')"
      HtmlAttribute "title"
        InterpolatedString "'Hi \#{name}'"
          Interpolation "\#{name}"
    HashAttributes "{alt: 'Hi \#{name}'}"
```

#### HTML

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

### Escaped interpolation and literal backslashes

#### Haml

```haml
%a(title='あ "Hi" it\'s \#{name} \\#{name} &')
```

#### Local variables

```json
{"name":"<"}
```

#### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(title='あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &')"
      HtmlAttribute "title"
        InterpolatedString "'あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &'"
          Interpolation "\#{name}"
```

#### HTML

```html
<a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
```

## Control flow

### A silent script

#### Haml

```haml
- greeting
```

#### Local variables

```json
{"greeting":"Hello"}
```

#### Syntax tree

```text
Document
  Control "- greeting"
```

#### HTML

```html
```

### Choosing a branch with elsif

#### Haml

```haml
- if score >= 90
  Excellent
- elsif score >= 60
  Pass
- else
  Try again
```

#### Local variables

```json
{"score":75}
```

#### Syntax tree

```text
Document
  Control "- if score >= 90"
    Text "Excellent"
  Control "- elsif score >= 60"
    Text "Pass"
  Control "- else"
    Text "Try again"
```

#### HTML

```html
Pass
```

### Rendering a notice with unless

#### Haml

```haml
- unless signed_in
  %a(href="/login") Sign in
```

#### Local variables

```json
{"signed_in":false}
```

#### Syntax tree

```text
Document
  Control "- unless signed_in"
    Tag "a"
      HtmlAttributes "(href=\"/login\")"
        HtmlAttribute "href"
          String "\"/login\""
      Text "Sign in"
```

#### HTML

```html
<a href="/login">Sign in</a>
```

### Matching a value with case

#### Haml

```haml
- case status
- when 'draft'
  Draft
- when 'published'
  Live
- else
  Unknown
```

#### Local variables

```json
{"status":"published"}
```

#### Syntax tree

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

#### HTML

```html
Live
```

### Iterating over a list

#### Haml

```haml
%ul
  - fruits.each do |fruit|
    %li= fruit
```

#### Local variables

```json
{"fruits":["Apple","Pear"]}
```

#### Syntax tree

```text
Document
  Tag "ul"
    Control "- fruits.each do |fruit|"
      Tag "li"
        Output "= fruit"
```

#### HTML

```html
<ul>
<li>Apple</li>
<li>Pear</li>
</ul>
```

### Nested tags and untrusted output

#### Haml

```haml
%ul
  - items.each do |item|
    %li.row{title: item}= item
```

#### Local variables

```json
{"items":["<&"]}
```

#### Syntax tree

```text
Document
  Tag "ul"
    Control "- items.each do |item|"
      Tag "li"
        Class ".row"
        HashAttributes "{title: item}"
        Output "= item"
```

#### HTML

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

### An empty else

#### Haml

```haml
- if false
  a
- else
b
```

#### Syntax tree

```text
Document
  Control "- if false"
    Text "a"
  Control "- else"
  Text "b"
```

#### HTML

```html
b
```

### Rescue and ensure inside an output block

#### Haml

```haml
= 1.times do
  - raise 'error'
- rescue
  recovered
- ensure
  done
%p after
```

#### Syntax tree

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

#### HTML

```html
1<p>after</p>
```

## Whitespace

### Whitespace between sibling elements

#### Haml

```haml
%span Hello
%strong Ruby
%span !
```

#### Syntax tree

```text
Document
  Tag "span"
    Text "Hello"
  Tag "strong"
    Text "Ruby"
  Tag "span"
    Text "!"
```

#### HTML

```html
<span>Hello</span>
<strong>Ruby</strong>
<span>!</span>
```

### Removing whitespace outside an element

#### Haml

```haml
%span Hello
%strong> Ruby
%span !
```

#### Syntax tree

```text
Document
  Tag "span"
    Text "Hello"
  Tag "strong"
    Text "Ruby"
  Tag "span"
    Text "!"
```

#### HTML

```html
<span>Hello</span><strong>Ruby</strong><span>!</span>
```

### Whitespace inside an element

#### Haml

```haml
%p
  Hello
  Ruby
```

#### Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
    Text "Ruby"
```

#### HTML

```html
<p>
Hello
Ruby
</p>
```

### Removing whitespace inside an element

#### Haml

```haml
%p<
  Hello
  Ruby
```

#### Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
    Text "Ruby"
```

#### HTML

```html
<p>Hello
Ruby</p>
```

### Whitespace control and nested output

#### Haml

```haml
%p<>
  = greeting
```

#### Local variables

```json
{"greeting":"Hello"}
```

#### Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

#### HTML (no trailing newline)

```html
<p>Hello</p>
```

### Interpolation inside a compact tag

#### Haml

```haml
%div<
  hello
  #{name}!
  world
```

#### Local variables

```json
{"name":"Ruby"}
```

#### Syntax tree

```text
Document
  Tag "div"
    Text "hello"
    InterpolatedText "\#{name}!"
      Interpolation "\#{name}"
    Text "world"
```

#### HTML

```html
<div>hello
Ruby!world</div>
```

### Preserved output

#### Haml

```haml
~ snippet
```

#### Local variables

```json
{"snippet":"<pre>first\nsecond</pre>"}
```

#### Syntax tree

```text
Document
  Output "~ snippet"
```

#### HTML

```html
&lt;pre&gt;first
second&lt;/pre&gt;
```

### Multiple lines inside code

#### Haml

```haml
%code
  a
  b
```

#### Syntax tree

```text
Document
  Tag "code"
    Text "a"
    Text "b"
```

#### HTML

```html
<code>a
b</code>
```

### Whitespace control across branches

#### Haml

```haml
- if true
  a
- else
  b
%br>
c
```

#### Syntax tree

```text
Document
  Control "- if true"
    Text "a"
  Control "- else"
    Text "b"
  Tag "br"
  Text "c"
```

#### HTML

```html
a<br>c
```

### A trimmed tag in else and LF line endings

#### Haml

```haml
- if true
  A
- else
  %b> B
```

#### Syntax tree

```text
Document
  Control "- if true"
    Text "A"
  Control "- else"
    Tag "b"
      Text "B"
```

#### HTML

```html
A
```

### A final branch inside a compact tag and LF line endings

#### Haml

```haml
%span<
  - if false
    A
  - else
    B
  C
```

#### Syntax tree

```text
Document
  Tag "span"
    Control "- if false"
      Text "A"
    Control "- else"
      Text "B"
    Text "C"
```

#### HTML

```html
<span>BC</span>
```

### A conditional inside pre and LF line endings

#### Haml

```haml
%pre
  A
  - if true
    B
  C
```

#### Syntax tree

```text
Document
  Tag "pre"
    Text "A"
    Control "- if true"
      Text "B"
    Text "C"
```

#### HTML

```html
<pre>A
BC</pre>
```

### An empty else inside textarea and LF line endings

#### Haml

```haml
%textarea
  - if true
    B
  - else
    -# empty
  C
```

#### Syntax tree

```text
Document
  Tag "textarea"
    Control "- if true"
      Text "B"
    Control "- else"
      HamlComment "-# empty"
    Text "C"
```

#### HTML

```html
<textarea>B
C</textarea>
```

### A conditional inside another branch and LF line endings

#### Haml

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

#### Syntax tree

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

#### HTML

```html
<pre>B
C</pre>
```

### A loop inside pre and LF line endings

#### Haml

```haml
%pre
  - 2.times do
    %i B
  C
```

#### Syntax tree

```text
Document
  Tag "pre"
    Control "- 2.times do"
      Tag "i"
        Text "B"
    Text "C"
```

#### HTML

```html
<pre><i>B</i><i>B</i>C</pre>
```

### A skipped loop inside pre and LF line endings

#### Haml

```haml
%pre
  A
  - 0.times do
    B
  C
```

#### Syntax tree

```text
Document
  Tag "pre"
    Text "A"
    Control "- 0.times do"
      Text "B"
    Text "C"
```

#### HTML

```html
<pre>A
C</pre>
```

## Multiline expressions

### Trailing whitespace in joined inline text

#### Haml

```haml
%p a |
  b |
```

#### Syntax tree

```text
Document
  Tag "p"
    Text "a |\n  b |"
```

#### HTML

```html
<p>a b</p>
```

### Continued Ruby followed by output

#### Haml

```haml
- total = subtotal + |
  tax |
= total
```

#### Local variables

```json
{"subtotal":10,"tax":2}
```

#### Syntax tree

```text
Document
  Control "- total = subtotal + tax"
  Output "= total"
```

#### HTML

```html
12
```

### Pipe-terminated Ruby followed by text

#### Haml

```haml
= 'a' +  |
  'b' + |
  'c' |
'd'
```

#### Syntax tree

```text
Document
  Output "= 'a' +  'b' + 'c'"
  Text "'d'"
```

#### HTML

```html
abc
'd'
```

### Literal pipes and block parameters

#### Haml

```haml
a|
- [1].each do |x |
  = x
```

#### Syntax tree

```text
Document
  Text "a|"
  Control "- [1].each do |x |"
    Output "= x"
```

#### HTML

```html
a|
1
```

### A continued attribute string

#### Haml

```haml
%div{title: "hello
  world #{name}"}
```

#### Local variables

```json
{"name":"<&"}
```

#### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{title: \"hello\n  world \#{name}\"}"
```

#### HTML

```html
<div title="hello
world &lt;&amp;"></div>
```

### Pipe-continued hash attributes

#### Haml

```haml
%input{ |
  type: "checkbox" |
} |
%hr
```

#### Syntax tree

```text
Document
  Tag "input"
    HashAttributes "{ |\n  type: \"checkbox\" |\n}"
  Tag "hr"
```

#### HTML

```html
<input type="checkbox">
<hr>
```

### Ruby operators and block parameters in multiline attributes

Hamli accepts this block parameter list. Haml 7.5.2 raises a Ruby syntax error.

#### Haml

```haml
%p{title: [1].map { |x |
  x |
  2 }.first || 0}
```

#### Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{title: [1].map { |x |\n  x |\n  2 }.first || 0}"
```

#### HTML

```html
<p title="3"></p>
```

### Line numbers after multiline attributes in a branch

#### Haml

```haml
- if true
  %p{a: 1 + 1,
    b: 2 + 2}
  = __LINE__
```

#### Syntax tree

```text
Document
  Control "- if true"
    Tag "p"
      HashAttributes "{a: 1 + 1,\n    b: 2 + 2}"
    Output "= __LINE__"
```

#### HTML

```html
<p a="2" b="4"></p>
4
```

## Filters

### A plain filter with Haml punctuation

#### Haml

```haml
:plain
  %p This is text
```

#### Syntax tree

```text
Document
  Filter "plain"
```

#### HTML

```html
%p This is text
```

### Escaping markup with a filter

#### Haml

```haml
:escaped
  <strong>News & events</strong>
```

#### Syntax tree

```text
Document
  Filter "escaped"
```

#### HTML

```html
&lt;strong&gt;News &amp; events&lt;/strong&gt;
```

### Plain JavaScript

#### Haml

```haml
:javascript
  showMenu();
```

#### Syntax tree

```text
Document
  Filter "javascript"
```

#### HTML

```html
<script>
  showMenu();
</script>
```

### A CSS filter

#### Haml

```haml
:css
  .notice { color: green; }
```

#### Syntax tree

```text
Document
  Filter "css"
```

#### HTML

```html
<style>
  .notice { color: green; }
</style>
```

### A CDATA section

#### Haml

```haml
:cdata
  score < 10
```

#### Syntax tree

```text
Document
  Filter "cdata"
```

#### HTML

```html
<![CDATA[
    score < 10
]]>
```

### An ERB filter

#### Haml

```haml
:erb
  <p><%= 2 + 3 %></p>
```

#### Syntax tree

```text
Document
  Filter "erb"
```

#### HTML

```html
<p>5</p>

```

### Ruby assignments and LF line endings

#### Haml

```haml
:ruby
  x = 42
  line = __LINE__
= x
= line
= __LINE__
```

#### Syntax tree

```text
Document
  Filter "ruby"
  Output "= x"
  Output "= line"
  Output "= __LINE__"
```

#### HTML

```html
42
3
6
```

### Nested JavaScript

#### Haml

```haml
%div
  :javascript
    if (ok) {
      run();
    }
```

#### Syntax tree

```text
Document
  Tag "div"
    Filter "javascript"
```

#### HTML

```html
<div>
<script>
  if (ok) {
    run();
  }
</script>
</div>
```

### A template literal in a second JavaScript filter

#### Haml

```haml
:javascript
 void 0;
:javascript
   const text = `a
   b`;
```

#### Syntax tree

```text
Document
  Filter "javascript"
  Filter "javascript"
```

#### HTML

```html
<script>
  void 0;
</script>
<script>
    const text = `a
    b`;
</script>
```

### A multiline JavaScript interpolation

#### Haml

```haml
:javascript
  x = #{[1,
    2].size};
```

#### Syntax tree

```text
Document
  Filter "javascript"
    Interpolation "\#{[1,\n    2].size}"
```

#### HTML

```html
<script>
  x = 2;
</script>
```

### Multiline expressions in an escaped filter

#### Haml

```haml
:escaped
  <#{[1,
    2].join('&')}>
```

#### Syntax tree

```text
Document
  Filter "escaped"
    Interpolation "\#{[1,\n    2].join('&')}"
```

#### HTML

```html
&lt;1&amp;2&gt;
```

### Escaped and unescaped occurrences of the same expression

#### Haml

```haml
:plain
  \#{1} #{1}
```

#### Syntax tree

```text
Document
  Filter "plain"
    Interpolation "\#{1}"
```

#### HTML

```html
#{1} 1

```

### Multiline plain text and LF line endings

#### Haml

```haml
:plain
  a#{1 +
    __LINE__}b
= __LINE__
```

#### Syntax tree

```text
Document
  Filter "plain"
    Interpolation "\#{1 +\n    __LINE__}"
  Output "= __LINE__"
```

#### HTML

```html
a4b

4
```

### Skipped blank lines

Hamli reports the original line numbers inside the filters. Haml 7.5.2 reports 1 and 5 instead of 3 and 6.

#### Haml

```haml
:preserve

  #{__LINE__}
:javascript

  #{__LINE__}
= __LINE__
```

#### Syntax tree

```text
Document
  Filter "preserve"
    Interpolation "\#{__LINE__}"
  Filter "javascript"
    Interpolation "\#{__LINE__}"
  Output "= __LINE__"
```

#### HTML

```html
3&#x000A;
<script>
  6
</script>
7
```

### An empty plain filter before a multiline expression

#### Haml

```haml
:plain
= { :a => "Bar",      |
    :b => "Baz" }[:a] |
```

#### Syntax tree

```text
Document
  Filter "plain"
  Output "= { :a => \"Bar\",      :b => \"Baz\" }[:a]"
```

#### HTML

```html

Bar
```

### An empty plain filter between preformatted lines

#### Haml

```haml
%pre
  Foo
  :plain
  Bar
```

#### Syntax tree

```text
Document
  Tag "pre"
    Text "Foo"
    Filter "plain"
    Text "Bar"
```

#### HTML

```html
<pre>Foo

Bar</pre>
```

### Line numbers across a Ruby filter

#### Haml

```haml
:ruby
  line = __LINE__
= line
= __LINE__
```

#### Syntax tree

```text
Document
  Filter "ruby"
  Output "= line"
  Output "= __LINE__"
```

#### HTML

```html
2
4
```

## Syntax errors

### An indented first line

#### Haml

```haml
  %p Hello
```

#### Parse errors

```text
unexpected indentation
```

### A skipped indentation level

#### Haml

```haml
%main
  %article
      %p Hello
```

#### Parse errors

```text
unexpected indentation
```

### An inconsistent dedent

#### Haml

```haml
%main
    %article
  %footer
```

#### Parse errors

```text
unexpected indentation
```

### Inline text followed by nested content

#### Haml

```haml
%p Hello
  %strong Ruby
```

#### Parse errors

```text
unexpected indentation
```

### Inline content on a self-closing tag

#### Haml

```haml
%br/ Hello
```

#### Parse errors

```text
self-closing tag cannot have content
```

### Nested content on a self-closing tag

#### Haml

```haml
%br/
  Hello
```

#### Parse errors

```text
unexpected indentation
```

### Nested content under an output expression

Hamli rejects the nested tag during parsing. Haml 7.5.2 generates Ruby that raises a `SyntaxError`.

#### Haml

```haml
= title
  %span More
```

#### Parse errors

```text
cannot nest content under an output expression
```

### An empty ID shortcut

#### Haml

```haml
%article#
```

#### Parse errors

```text
unsupported syntax
```

### An empty class shortcut

#### Haml

```haml
%article.
```

#### Parse errors

```text
unsupported syntax
```

### An unclosed attribute hash

#### Haml

```haml
%a{href: "/help"
```

#### Parse errors

```text
unclosed attribute hash
```

### An unclosed HTML attribute list

Hamli reports the missing closing parenthesis. Haml 7.5.2 renders `<a href="/help">-#</a>` instead.

#### Haml

```haml
%a(href="/help"
```

#### Parse errors

```text
unclosed attribute list
```

### A missing attribute value

#### Haml

```haml
%a(href=)
```

#### Parse errors

```text
invalid attribute list
```

### Unclosed object reference

#### Haml

```haml
%p[user
```

#### Parse errors

```text
unclosed object reference
```

### An unclosed interpolation

Hamli reports the missing closing brace. Haml 7.5.2 raises a `NoMethodError`.

#### Haml

```haml
%p Hello #{name
```

#### Parse errors

```text
unclosed interpolation
```

### An else without a preceding branch

#### Haml

```haml
- else
  %p Missing
```

#### Parse errors

```text
unexpected else
```

### An explicit end after an indented block

#### Haml

```haml
- if true
  %p Hello
- end
```

#### Parse errors

```text
explicit end
```
