signature EMAIL =
sig
  (* `ctype` is the part's Content-Type value ("text/plain" when it has none);
     `body` is the exact bytes of the part: line endings are not converted. *)
  type part = { ctype : string, body : string }
  type message = { headers : (string * string) list, parts : part list }

  (* Accepts CRLF and LF input. Folded headers are unfolded. A part's headers
     other than Content-Type are dropped; use parseFull to keep them. *)
  val parseMultipart : string -> message

  (* Writes the message headers and all parts. A multipart Content-Type keeps
     its subtype and parameters, except that the boundary is replaced by one
     that occurs in no part; any other Content-Type becomes multipart/mixed.
     CR and LF are removed from header names and values. Lines end in LF, or
     in CRLF when some body contains a CR. *)
  val serialize : message -> string

  (* The same with every part header, such as Content-Transfer-Encoding.
     `headers` of a part holds all but its Content-Type, in order. Use this
     pair to parse a message and write it back without changing its meaning. *)
  type fullPart = { headers : (string * string) list, ctype : string, body : string }
  type fullMessage = { headers : (string * string) list, parts : fullPart list }
  val parseFull : string -> fullMessage
  val serializeFull : fullMessage -> string
end
