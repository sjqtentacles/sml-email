# sml-email

[![CI](https://github.com/sjqtentacles/sml-email/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-email/actions/workflows/ci.yml)

MIME multipart email parser and serialiser for Standard ML. Parses raw MIME
messages into structured records and serialises them back to a text
representation.

## API sketch

```sml
(* Parse a raw MIME message string *)
val raw = String.concat [
  "MIME-Version: 1.0\r\n",
  "Content-Type: multipart/mixed; boundary=\"sep\"\r\n",
  "\r\n",
  "--sep\r\n",
  "Content-Type: text/plain\r\n",
  "\r\n",
  "Hello, world!\r\n",
  "--sep--\r\n"
]

val msg : Email.message = Email.parseMultipart raw
val parts = #parts msg          (* [{ ctype = "text/plain", body = "Hello, world!" }] *)
val hdrs  = #headers msg        (* [("MIME-Version","1.0"), ("Content-Type","multipart/mixed; boundary=\"sep\"")] *)

(* Serialise back to MIME text *)
val out : string = Email.serialize msg
```

## Types

```sml
type part    = { ctype : string, body : string }
type message = { headers : (string * string) list, parts : part list }

type fullPart    = { headers : (string * string) list, ctype : string, body : string }
type fullMessage = { headers : (string * string) list, parts : fullPart list }
```

A part's `Content-Type` value is in `ctype` (`"text/plain"` if it has none);
the `headers` of a `fullPart` are all the others, in order.

`parseMultipart` and `serialize` work on `message` and drop part headers other
than `Content-Type`. To write a parsed message back without losing, for example,
a `Content-Transfer-Encoding`, use `parseFull : string -> fullMessage` and
`serializeFull : fullMessage -> string`.

## What is parsed

- Top-level MIME headers (key: value), with folded headers unfolded
- `Content-Type` boundary parameter detection: any letter case, quoted or not
- Per-part headers and body extraction for `multipart/*` messages
- CRLF and LF line endings; part bodies are returned byte for byte, so a body
  from a CRLF message keeps its CRLFs

## What is serialised

- All message headers and, with `serializeFull`, all part headers, with CR and
  LF removed from them
- A `multipart/*` `Content-Type` keeps its subtype and other parameters, but its
  boundary is replaced by `simple`, or `simple1`, `simple2`, ... if a part
  contains such a line; any other `Content-Type` becomes `multipart/mixed`
- Lines end in LF, or in CRLF when some body contains a CR

## Known limitations

- **Single nesting level**: nested `multipart` parts (e.g. `multipart/alternative`
  inside `multipart/mixed`) are not recursively parsed; the inner MIME structure
  is returned as a raw `body` string.
- **No content-transfer-encoding decoding**: base64, quoted-printable, etc. are
  returned as-is in the `body` field.
- Text before the first boundary and after the last one is dropped, and
  `serialize` does not fold long headers.

## Example

`make example` builds and runs [`examples/demo.sml`](examples/demo.sml), which
parses a raw `multipart/mixed` message, inspects its headers and parts,
serializes it back, and re-parses the round trip (output is byte-identical
under MLton and Poly/ML):

```
Email demo
headers:
  From: alice@example.com
  To: bob@example.com
  Subject: Weekly report
  Content-Type: multipart/mixed; boundary=XYZ
parts: 2
  [text/plain] Hi Bob, the report is attached.
  [text/html] <p>Hi Bob, the report is attached.</p>

re-serialized message:
From: alice@example.com
To: bob@example.com
Subject: Weekly report
Content-Type: multipart/mixed; boundary=simple

--simple
Content-Type: text/plain

Hi Bob, the report is attached.
--simple
Content-Type: text/html

<p>Hi Bob, the report is attached.</p>
--simple--

round-trip part count = 2
```

## Installing with smlpkg

```sh
smlpkg add github.com/sjqtentacles/sml-email
smlpkg sync
```

Reference from your `.mlb`:

```
lib/github.com/sjqtentacles/sml-email/email.mlb
```

## Building and testing

```sh
make test        # MLton
make test-poly   # Poly/ML
make all-tests   # both
make clean
```

## Project layout

```
sml.pkg
Makefile
lib/github.com/sjqtentacles/sml-email/
  email.sig     EMAIL signature
  email.sml     header parser + boundary detection + part extraction
  email.mlb
test/
  test.sml      hand-written MIME literal tests + round-trip test
```

## License

MIT. See [LICENSE](LICENSE).
