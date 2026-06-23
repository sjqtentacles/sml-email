signature EMAIL =
sig
  type part = { ctype : string, body : string }
  type message = { headers : (string * string) list, parts : part list }
  val parseMultipart : string -> message
  val serialize : message -> string
end
