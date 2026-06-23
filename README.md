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
