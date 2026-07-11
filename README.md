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
```

## What is parsed

- Top-level MIME headers (key: value)
- `Content-Type` boundary parameter detection
- Per-part headers and body extraction for `multipart/*` messages
- CRLF and LF line endings

## Known limitations

- **Single nesting level**: nested `multipart` parts (e.g. `multipart/alternative`
  inside `multipart/mixed`) are not recursively parsed; the inner MIME structure
  is returned as a raw `body` string.
- **No content-transfer-encoding decoding**: base64, quoted-printable, etc. are
  returned as-is in the `body` field.
- **No header folding**: multi-line (folded) headers are not unfolded; each line
  is treated as a separate header.
- `serialize` uses a fixed boundary string; headers are not preserved verbatim
  (this is a known simplification — a full MIME serialiser is out of scope).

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
