# Haml guide

Haml is a template language that turns indented text and Ruby expressions into HTML. Each example pairs a standalone Haml template with its rendered HTML.

1. [1 Elements](#1-elements)
   - [1.1 Tags and inline content](#11-tags-and-inline-content)
   - [1.2 Nesting](#12-nesting)
   - [1.3 Void elements](#13-void-elements)
   - [1.4 Tag names](#14-tag-names)
   - [1.5 Doctype](#15-doctype)
   - [1.6 Classes and IDs](#16-classes-and-ids)
   - [1.7 Class and ID shortcuts](#17-class-and-id-shortcuts)
   - [1.8 Combining shortcuts](#18-combining-shortcuts)
2. [2 Text and comments](#2-text-and-comments)
   - [2.1 Plain text](#21-plain-text)
   - [2.2 Escaping the first character](#22-escaping-the-first-character)
   - [2.3 HTML comments](#23-html-comments)
   - [2.4 Conditional comments](#24-conditional-comments)
   - [2.5 Haml comments](#25-haml-comments)
3. [3 Attributes](#3-attributes)
   - [3.1 HTML-style attributes](#31-html-style-attributes)
   - [3.2 Ruby hashes](#32-ruby-hashes)
   - [3.3 Boolean attributes](#33-boolean-attributes)
   - [3.4 Data and ARIA attributes](#34-data-and-aria-attributes)
   - [3.5 Attribute merging and object references](#35-attribute-merging-and-object-references)
   - [3.6 Combining shortcuts with attributes](#36-combining-shortcuts-with-attributes)
   - [3.7 Arrays and conditional values](#37-arrays-and-conditional-values)
   - [3.8 Object references](#38-object-references)
4. [4 Ruby](#4-ruby)
   - [4.1 Printing a Ruby expression](#41-printing-a-ruby-expression)
   - [4.2 HTML escaping](#42-html-escaping)
   - [4.3 Interpolating text](#43-interpolating-text)
   - [4.4 Literal interpolation markers](#44-literal-interpolation-markers)
   - [4.5 Escaping interpolated text](#45-escaping-interpolated-text)
   - [4.6 Interpolation in attributes](#46-interpolation-in-attributes)
   - [4.7 Running Ruby without output](#47-running-ruby-without-output)
   - [4.8 Choosing a branch](#48-choosing-a-branch)
   - [4.9 Iteration](#49-iteration)
   - [4.10 Joining lines with a pipe](#410-joining-lines-with-a-pipe)
5. [5 Whitespace](#5-whitespace)
   - [5.1 Whitespace around an element](#51-whitespace-around-an-element)
   - [5.2 Whitespace inside an element](#52-whitespace-inside-an-element)
   - [5.3 Preserving line breaks](#53-preserving-line-breaks)
6. [6 Filters](#6-filters)
   - [6.1 Filter dependencies](#61-filter-dependencies)
   - [6.2 Plain and escaped text](#62-plain-and-escaped-text)
   - [6.3 JavaScript, CSS and CDATA](#63-javascript-css-and-cdata)
   - [6.4 Markdown](#64-markdown)
   - [6.5 Sass and SCSS](#65-sass-and-scss)
   - [6.6 CoffeeScript](#66-coffeescript)
   - [6.7 ERB and Ruby](#67-erb-and-ruby)

For more detailed examples, see the [Haml specification](haml_specification.md).

## 1 Elements

Start the first line at the left margin. Use the same indentation step throughout a template. Lines at the same indentation are siblings. A deeper line belongs to the element above it. Moving back out ends that element without a closing tag.

### 1.1 Tags and inline content

Write `%` followed by a tag name. Haml supplies the closing tag for `div`.

Haml

```haml
%div
```

HTML

```html
<div></div>
```

---

To put text inside the element, leave a space after the tag name and write the text on the same line.

Haml

```haml
%div Hello world
```

HTML

```html
<div>Hello world</div>
```

### 1.2 Nesting

Indent a tag beneath another tag to make it a child of that element.

Haml

```haml
%div
  %div
```

HTML

```html
<div>
<div></div>
</div>
```

---

The child can have its own inline content. Here the heading belongs to the article.

Haml

```haml
%article
  %h2 Hello
```

HTML

```html
<article>
<h2>Hello</h2>
</article>
```

---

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

HTML

```html
<article>
<h2>Release notes</h2>
<p>Two new filters</p>
</article>
<footer>Read more</footer>
```

---

When a tag has both text and nested tags, put the text on its own indented line. A tag with inline text cannot also have indented children.

Haml

```haml
%p
  Hello
  %strong Ruby
```

HTML

```html
<p>
Hello
<strong>Ruby</strong>
</p>
```

### 1.3 Void elements

HTML void elements such as `br` and `img` have no closing tag. Haml recognizes these names automatically. Use a slash only when you intend the element to have no content.

Haml

```haml
%br
```

HTML

```html
<br>
```

---

A trailing `/` explicitly marks a tag as empty. For `br`, both forms produce the same HTML.

Haml

```haml
%br/
```

HTML

```html
<br>
```

---

An image can have attributes even though it has no content. Put the attributes in parentheses after `%img`.

Haml

```haml
%img(src="/logo.png" alt="Logo")
```

HTML

```html
<img alt="Logo" src="/logo.png">
```

### 1.4 Tag names

A hyphen can be part of a tag name. In `%turbo-frame#notifications`, the tag name ends at `#`, which introduces the ID.

Haml

```haml
%turbo-frame#notifications
```

HTML

```html
<turbo-frame id="notifications"></turbo-frame>
```

### 1.5 Doctype

Place `!!!` at the start of a document to emit the default HTML5 doctype.

Haml

```haml
!!!
```

HTML

```html
<!DOCTYPE html>
```

---

You can also write `!!! 5` explicitly. Put the root element at the same indentation as the doctype.

Haml

```haml
!!! 5
%html(lang="en")
  %body Hello
```

HTML

```html
<!DOCTYPE html>
<html lang="en">
<body>Hello</body>
</html>
```

### 1.6 Classes and IDs

A class describes a group of elements. An ID identifies one element on the page. The shortcuts follow the tag name without spaces.

Haml

```haml
%article.post#featured Latest release
```

HTML

```html
<article class="post" id="featured">Latest release</article>
```

### 1.7 Class and ID shortcuts

Write `.card` to give an element the class `card`. Without a tag name, Haml supplies a `div`.

Haml

```haml
.card
```

HTML

```html
<div class="card"></div>
```

---

Use `#` for an ID.

Haml

```haml
#navigation
```

HTML

```html
<div id="navigation"></div>
```

---

Follow the shortcut with a space to add inline content.

Haml

```haml
.notice Hello
```

HTML

```html
<div class="notice">Hello</div>
```

---

Combine the shortcuts to set both attributes on the same element.

Haml

```haml
.card#featured
```

HTML

```html
<div class="card" id="featured"></div>
```

### 1.8 Combining shortcuts

Append each class with its own dot. Haml joins the names with spaces.

Haml

```haml
%article.card.featured
```

HTML

```html
<article class="card featured"></article>
```

---

An ID can precede the classes.

Haml

```haml
%article#main.card.featured
```

HTML

```html
<article class="card featured" id="main"></article>
```

## 2 Text and comments

The first character of a line can change its meaning. Use a backslash to print a marker literally, a slash to send a comment to the browser, or `-#` to leave a note in the template only.

### 2.1 Plain text

A line of ordinary text passes through to the output.

Haml

```haml
Hello
```

HTML

```html
Hello
```

---

A slash inside a paragraph is part of its text. At the start of a line it would open a comment.

Haml

```haml
%p /docs
```

HTML

```html
<p>/docs</p>
```

### 2.2 Escaping the first character

Start a line with `\` to write a character that would otherwise introduce Haml syntax. The backslash disappears from the output.

Haml

```haml
\%article
```

HTML

```html
%article
```

---

The same escape lets you print a leading `=` without evaluating Ruby.

Haml

```haml
\= total
```

HTML

```html
= total
```

---

Use it before `-` to keep the hyphen in the text.

Haml

```haml
\- Draft
```

HTML

```html
- Draft
```

### 2.3 HTML comments

Start a line with `/` to include a comment in the HTML.

Haml

```haml
/ Main navigation
```

HTML

```html
<!-- Main navigation -->
```

---

Indent Haml beneath the slash to render markup inside the comment.

Haml

```haml
/
  %div Preview
```

HTML

```html
<!--
<div>Preview</div>
-->
```

---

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

HTML

```html
<!--
Build 42
-->
```

### 2.4 Conditional comments

In an HTML email, you may see `/[if mso]` around content for Microsoft Outlook. Haml copies the condition into the comment. The email client decides whether to display the content.

Haml

```haml
/[if mso]
  %p Outlook only
```

HTML

```html
<!--[if mso]>
<p>Outlook only</p>
<![endif]-->
```

### 2.5 Haml comments

Use `-#` for a note that readers of the HTML should never see.

Haml

```haml
-# Internal note
```

HTML

```html
```

---

Inside an element, the comment disappears and the element remains.

Haml

```haml
%div
  -# Hidden note
```

HTML

```html
<div>
</div>
```

---

Indent a whole block under `-#` to omit it, including its nested lines.

Haml

```haml
-#
  Draft
    Not published
```

HTML

```html
```

## 3 Attributes

Use parentheses for simple values and a Ruby hash for expressions. Both forms can read local variables. In Rails, those variables often come from the locals passed to a partial.

### 3.1 HTML-style attributes

Write attributes in parentheses after the tag name. Quote a literal value.

Haml

```haml
%a(href="/docs")
```

HTML

```html
<a href="/docs"></a>
```

---

Leave a variable name unquoted to read its value.

Haml

```haml
%a(href=url)
```

Local variables

```json
{"url":"/docs"}
```

HTML

```html
<a href="/docs"></a>
```

---

Separate attributes with spaces.

Haml

```haml
%a(href=url title=label)
```

Local variables

```json
{"url":"/docs","label":"Documentation"}
```

HTML

```html
<a href="/docs" title="Documentation"></a>
```

---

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

HTML

```html
<a href="/docs" title="Documentation"></a>
```

### 3.2 Ruby hashes

Use braces to supply attributes as a Ruby hash. Here the symbol `:href` supplies the name and `url` supplies the value.

Haml

```haml
%a{ :href => url }
```

Local variables

```json
{"url":"/docs"}
```

HTML

```html
<a href="/docs"></a>
```

---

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

HTML

```html
<a href="/docs" title="Documentation"></a>
```

---

Both forms can appear on the same tag.

Haml

```haml
%a(href="/help"){title: "Read the guide"} Help
```

HTML

```html
<a href="/help" title="Read the guide">Help</a>
```

---

A Ruby hash can compute an attribute value. This link uses the same page number for its URL and its label.

Haml

```haml
%a{href: "/posts?page=#{page}"} Page #{page}
```

Local variables

```json
{"page":2}
```

HTML

```html
<a href="/posts?page=2">Page 2</a>
```

### 3.3 Boolean attributes

Whether a false value removes an attribute depends on its name. Check the rendered HTML when a browser or a JavaScript controller depends on the difference between a missing attribute and the string `"false"`.

An attribute without an explicit value receives `true`. For an ordinary attribute, Haml writes that value as text.

Haml

```haml
%div(custom)
```

HTML

```html
<div custom="true"></div>
```

---

For a recognized boolean attribute such as `disabled`, the name alone expresses the enabled state.

Haml

```haml
%button(disabled)
```

HTML

```html
<button disabled></button>
```

---

A local variable can control whether the attribute appears.

Haml

```haml
%input(checked=selected)
```

Local variables

```json
{"selected":true}
```

HTML

```html
<input checked>
```

---

With `true`, the checkbox starts checked.

Haml

```haml
%input(type="checkbox" checked=true)
```

HTML

```html
<input checked type="checkbox">
```

---

With `false`, the `checked` attribute disappears.

Haml

```haml
%input(type="checkbox" checked=false)
```

HTML

```html
<input type="checkbox">
```

---

Use the string `"false"` when an ARIA state must be present and explicitly false. Compare the nested boolean example below.

Haml

```haml
%button{aria: {expanded: "false"}} Details
```

HTML

```html
<button aria-expanded="false">Details</button>
```

### 3.4 Data and ARIA attributes

A hash under `data` expands into attributes whose names start with `data-`. Both the key and the value can come from variables.

Haml

```haml
%div{ :data => { key => value } }
```

Local variables

```json
{"key":"theme","value":"dark"}
```

HTML

```html
<div data-theme="dark"></div>
```

---

Each extra level contributes another part to the name.

Haml

```haml
%button{data: {dialog: {target: "help"}}} Help
```

HTML

```html
<button data-dialog-target="help">Help</button>
```

---

In these nested `aria` and `data` hashes, keys with false values are omitted.

Haml

```haml
%button{aria: {expanded: false}, data: {loading: false}} Details
```

HTML

```html
<button>Details</button>
```

### 3.5 Attribute merging and object references

A Rails partial can use a shortcut for a permanent class and add a state class through a hash. With arrays, false entries disappear. Class names join with spaces and ID parts join with underscores.

Haml

```haml
%li.item{class: [current && "active"]}= label
```

Local variables

```json
{"current":true,"label":"Profile"}
```

HTML

```html
<li class="item active">Profile</li>
```

---

With the same template and a different state, only the permanent class remains.

Haml

```haml
%li.item{class: [current && "active"]}= label
```

Local variables

```json
{"current":false,"label":"Profile"}
```

HTML

```html
<li class="item">Profile</li>
```

### 3.6 Combining shortcuts with attributes

A class supplied in parentheses follows the class from the shortcut.

Haml

```haml
%article.card(class="featured")
```

HTML

```html
<article class="card featured"></article>
```

---

An ID supplied in a hash joins the shortcut ID with an underscore.

Haml

```haml
%article#post{id: 42}
```

HTML

```html
<article id="post_42"></article>
```

---

When all three forms supply classes, the shortcut comes first, followed by the parenthesized value and then the Ruby hash values.

Haml

```haml
.card{class: ['featured', 'new']}(class="pinned")
```

HTML

```html
<div class="card pinned featured new"></div>
```

### 3.7 Arrays and conditional values

Use an array to add a class conditionally. A false entry drops out of the list.

Haml

```haml
%article{class: ["card", featured && "featured"]}
```

Local variables

```json
{"featured":false}
```

HTML

```html
<article class="card"></article>
```

---

In an ID array, underscores separate the parts.

Haml

```haml
%article{id: ["post", number]}
```

Local variables

```json
{"number":42}
```

HTML

```html
<article id="post_42"></article>
```

Class order in the HTML does not decide which CSS rule wins.

### 3.8 Object references

Write `%div[user]` to derive a class and ID from a record. By default, the class name is converted to snake case, so `BlogPost` becomes `blog_post`. An object can override the name with `haml_object_ref`. Hamli uses `to_key` when available and falls back to `id` when the method is absent. An unsaved record with a nil key gets the suffix `new`.

Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user]
```

HTML

```html
<div class="user" id="user_42"></div>
```

---

A second argument prefixes both the class and the ID.

Haml

```haml
- user = Struct.new(:haml_object_ref, :id).new('user', 42)
%div[user, :author]
```

HTML

```html
<div class="author_user" id="author_user_42"></div>
```

## 4 Ruby

Use `=` when the entire value comes from Ruby and `#{...}` when an expression sits inside text. These examples use ordinary strings. Rails helpers can return HTML-safe strings, which follow different escaping rules.

### 4.1 Printing a Ruby expression

Start a line with `=` to insert the value of a Ruby expression.

Haml

```haml
= greeting
```

Local variables

```json
{"greeting":"Hello"}
```

HTML

```html
Hello
```

---

Put `=` immediately after a tag name to insert the value inside the element.

Haml

```haml
%div= title
```

Local variables

```json
{"title":"News & events"}
```

HTML

```html
<div>News &amp; events</div>
```

---

A space before `=` turns the rest of the line into literal text.

Haml

```haml
%p = total
```

HTML

```html
<p>= total</p>
```

### 4.2 HTML escaping

By default, `=` escapes HTML characters in the value. The ampersand becomes `&amp;`.

Haml

```haml
%p= greeting
```

Local variables

```json
{"greeting":"A & B"}
```

HTML

```html
<p>A &amp; B</p>
```

---

Use `&=` to request escaping explicitly.

Haml

```haml
&= title
```

Local variables

```json
{"title":"Books & games"}
```

HTML

```html
Books &amp; games
```

---

Use `!=` to insert trusted HTML verbatim. Untrusted values can introduce markup or scripts.

Haml

```haml
!= title
```

Local variables

```json
{"title":"Books & games"}
```

HTML

```html
Books & games
```

---

With `&=` after the tag, the ampersand becomes an entity.

Haml

```haml
%p&= title
```

Local variables

```json
{"title":"News & events"}
```

HTML

```html
<p>News &amp; events</p>
```

---

Switching to `!=` keeps the ampersand as written.

Haml

```haml
%p!= title
```

Local variables

```json
{"title":"News & events"}
```

HTML

```html
<p>News & events</p>
```

---

In a view, render a visitor-supplied title with escaping enabled. The browser displays the angle brackets as text.

Haml

```haml
%h1= title
```

Local variables

```json
{"title":"A <draft> & notes"}
```

HTML

```html
<h1>A &lt;draft&gt; &amp; notes</h1>
```

### 4.3 Interpolating text

Use `==` to combine literal text and Ruby expressions without quoting the whole line. Haml evaluates the expression inside `#{...}`.

Haml

```haml
== Total: #{price * quantity}
```

Local variables

```json
{"price":3,"quantity":4}
```

HTML

```html
Total: 12
```

---

Embed a Ruby expression in text with `#{...}`. Here the angle brackets in the name are escaped.

Haml

```haml
%p Hello #{name}
```

Local variables

```json
{"name":"<Ruby>"}
```

HTML

```html
<p>Hello &lt;Ruby&gt;</p>
```

---

An expression can begin a line.

Haml

```haml
#{greeting} Ruby
```

Local variables

```json
{"greeting":"Hello"}
```

HTML

```html
Hello Ruby
```

---

Each expression in a line is evaluated separately.

Haml

```haml
%p #{name} has #{count} messages.
```

Local variables

```json
{"name":"Ada","count":3}
```

HTML

```html
<p>Ada has 3 messages.</p>
```

---

Ruby blocks can appear inside an interpolation. If the braces become hard to follow, calculate the value on a separate line with `-`.

Haml

```haml
%p Total: #{items.sum { |item| item['price'] }} dollars
```

Local variables

```json
{"items":[{"price":1},{"price":2}]}
```

HTML

```html
<p>Total: 3 dollars</p>
```

---

Haml

```haml
- total = items.sum { |item| item['price'] }
%p Total: #{total} dollars
```

Local variables

```json
{"items":[{"price":1},{"price":2}]}
```

HTML

```html
<p>Total: 3 dollars</p>
```

### 4.4 Literal interpolation markers

Inside text, put a backslash before `#{` to keep the marker and its contents literal.

Haml

```haml
%p Hello \#{name}
```

Local variables

```json
{"name":"Ada"}
```

HTML

```html
<p>Hello #{name}</p>
```

### 4.5 Escaping interpolated text

Use `&` followed by a space to escape interpolated values. The literal text around each expression stays as written.

Haml

```haml
& Welcome, #{name}!
```

Local variables

```json
{"name":"A & B"}
```

HTML

```html
Welcome, A &amp; B!
```

---

Use `!` followed by a space only when the interpolated content is trusted. Here the emphasis becomes part of the HTML.

Haml

```haml
! Welcome, #{name}!
```

Local variables

```json
{"name":"<em>Sam</em>"}
```

HTML

```html
Welcome, <em>Sam</em>!
```

### 4.6 Interpolation in attributes

A quoted HTML-style attribute can contain expressions. The result is escaped for use in HTML.

Haml

```haml
%p(title="Hi #{name}")
```

Local variables

```json
{"name":"<&"}
```

HTML

```html
<p title="Hi &lt;&amp;"></p>
```

---

Single quotes behave differently across the two attribute forms. The parenthesized title interpolates the name, while the Ruby string in the hash keeps the marker.

Haml

```haml
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

Local variables

```json
{"name":"Alice"}
```

HTML

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

### 4.7 Running Ruby without output

Use `-` to run code silently and `=` to print the result. Indentation defines the body of a Ruby block. Return to the previous indentation to close it. Omit the Ruby `end`. In a Rails view, keep the choice of what to display here and prepare the data in a controller or helper.

Start a line with `-` to evaluate Ruby without inserting its return value into the HTML.

Haml

```haml
- greeting
```

Local variables

```json
{"greeting":"Hello"}
```

HTML

```html
```

### 4.8 Choosing a branch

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

HTML

```html
Pass
```

---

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

HTML

```html
<a href="/login">Sign in</a>
```

---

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

HTML

```html
Live
```

### 4.9 Iteration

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

HTML

```html
<ul>
<li>Apple</li>
<li>Pear</li>
</ul>
```

---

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

HTML

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

---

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

HTML

```html
<p>No posts yet.</p>
```

### 4.10 Joining lines with a pipe

A newline normally ends a Haml statement. Use a continuation marker to join lines of text or Ruby. Inside an attribute hash, a comma can already signal that another pair follows.

End each line to be joined with a space and `|`, including the last one. Here the words form one paragraph.

Haml

```haml
%p a |
  b |
```

HTML

```html
<p>a b</p>
```

---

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

HTML

```html
12
```

---

The first unmarked line begins separate content. The quotes around `d` are literal text.

Haml

```haml
= 'a' +  |
  'b' + |
  'c' |
'd'
```

HTML

```html
abc
'd'
```

---

You can also join the lines of the whole attribute hash with pipes. The next tag remains a sibling.

Haml

```haml
%input{ |
  type: "checkbox" |
} |
%hr
```

HTML

```html
<input type="checkbox">
<hr>
```

---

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

HTML

```html
<a href="/account" title="Manage your profile">Account</a>
```

## 5 Whitespace

Use `>` for whitespace outside a tag and `<` for whitespace inside it. Put the marker after the tag name, shortcuts and attributes, before the output operator. These markers affect the generated HTML, even when a browser would collapse the whitespace on screen.

### 5.1 Whitespace around an element

By default, these three sibling elements render on separate lines.

Haml

```haml
%span Hello
%strong Ruby
%span !
```

HTML

```html
<span>Hello</span>
<strong>Ruby</strong>
<span>!</span>
```

---

Append `>` to the middle tag to remove whitespace immediately before and after it.

Haml

```haml
%span Hello
%strong> Ruby
%span !
```

HTML

```html
<span>Hello</span><strong>Ruby</strong><span>!</span>
```

---

To attach punctuation to a link, trim around it. This also removes the newline before the link, so the preceding text here ends with an opening parenthesis.

Haml

```haml
Read (
%a(href="/docs")> the guide
).
```

HTML

```html
Read (<a href="/docs">the guide</a>).
```

### 5.2 Whitespace inside an element

With nested text, the opening and closing tags normally occupy their own lines.

Haml

```haml
%p
  Hello
  Ruby
```

HTML

```html
<p>
Hello
Ruby
</p>
```

---

Append `<` to trim whitespace just inside the tags. The newline between the two text lines remains.

Haml

```haml
%p<
  Hello
  Ruby
```

HTML

```html
<p>Hello
Ruby</p>
```

---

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

HTML

```html
<p>Hello</p>
```

### 5.3 Preserving line breaks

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

HTML

```html
<pre>first
second</pre>
```

---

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

HTML

```html
<pre>first&#x000A;second</pre>
```

## 6 Filters

A filter takes the indented lines below its name as a single input. Return to the original indentation to resume Haml.

### 6.1 Filter dependencies

Add the gems for the filters you render to your Gemfile. Parsing a template with `Hamli.parse` requires no additional gems.

| Filter | Gems to add alongside `hamli` | Notes |
| --- | --- | --- |
| `:plain`, `:escaped`, `:preserve`, `:ruby`, `:css`, `:javascript`, `:cdata` | None | Hamli handles these directly. |
| `:erb` | `tilt` | Hamli already depends on `erb`. |
| `:markdown` | `tilt` and `redcarpet` | You can substitute another Markdown engine supported by Tilt. |
| `:sass`, `:scss` | `tilt` and `sass` | These examples use Ruby Sass. You can substitute another Sass compiler supported by Tilt. |
| `:coffee`, `:coffeescript` | `tilt` and `coffee-script` | Also install a JavaScript runtime supported by ExecJS, such as Node.js. |

### 6.2 Plain and escaped text

Start a filter with `:` and indent its input. The `:plain` filter keeps the Haml tag marker as text.

Haml

```haml
:plain
  %p This is text
```

HTML

```html
%p This is text
```

---

The `:escaped` filter converts HTML characters to entities.

Haml

```haml
:escaped
  <strong>News & events</strong>
```

HTML

```html
&lt;strong&gt;News &amp; events&lt;/strong&gt;
```

---

Both filters recognize `#{...}`. Use `:escaped` to display markup as text, including markup that comes from a variable. The `%p` here remains literal.

Haml

```haml
:escaped
  %p #{name}
```

Local variables

```json
{"name":"A & B"}
```

HTML

```html
%p A &amp; B
```

---

Use `:preserve` when a block of text needs to retain line breaks as character references.

Haml

```haml
:preserve
  First line
  Second line
```

HTML

```html
First line&#x000A;Second line&#x000A;
```

### 6.3 JavaScript, CSS and CDATA

The `:javascript` filter wraps its content in a script element.

Haml

```haml
:javascript
  showMenu();
```

HTML

```html
<script>
  showMenu();
</script>
```

---

Use `:css` for an inline style element.

Haml

```haml
:css
  .notice { color: green; }
```

HTML

```html
<style>
  .notice { color: green; }
</style>
```

---

Use `:cdata` to wrap text in a CDATA section.

Haml

```haml
:cdata
  score < 10
```

HTML

```html
<![CDATA[
    score < 10
]]>
```

### 6.4 Markdown

Use `:markdown` to write a section of a page in Markdown. The Markdown engine supplies the paragraph and emphasis tags. Returning to the outer indentation resumes Haml.

Haml

```haml
:markdown
  Read the **release notes**.
%p Updated today.
```

HTML

```html
<p>Read the <strong>release notes</strong>.</p>

<p>Updated today.</p>
```

### 6.5 Sass and SCSS

Use `:sass` for indented Sass. The compiler resolves `$gap` before Haml wraps the CSS in a `style` element.

Haml

```haml
:sass
  $gap: 1rem
  .card
    padding: $gap
```

HTML

```html
<style>
  .card {
    padding: 1rem; }
</style>
```

---

Use `:scss` for the same rule with braces and semicolons. The exact CSS formatting depends on the compiler.

Haml

```haml
:scss
  $gap: 1rem;
  .card { padding: $gap; }
```

HTML

```html
<style>
  .card {
    padding: 1rem; }
</style>
```

### 6.6 CoffeeScript

`:coffee` and `:coffeescript` are aliases. Both compile CoffeeScript into JavaScript and wrap it in a `script` element. For example, indent `console.log 'Ready'` beneath `:coffee` to generate a script that calls `console.log('Ready')`. Use `:javascript` when the input is already JavaScript.

### 6.7 ERB and Ruby

The `:erb` filter uses Tilt to render an embedded ERB template. See [filter dependencies](#61-filter-dependencies) for setup.

Haml

```haml
:erb
  <p><%= 2 + 3 %></p>
```

HTML

```html
<p>5</p>

```

---

The `:ruby` filter runs statements without printing their return values. Assignments remain visible after the filter.

Haml

```haml
:ruby
  price = 12
  quantity = 3
%p= price * quantity
```

HTML

```html
<p>36</p>
```
