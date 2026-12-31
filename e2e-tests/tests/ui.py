from dataclasses import dataclass
from typing import Any, Iterator


@dataclass
class Rect:
    x: int
    y: int
    width: int
    height: int


class _Token:
    def __init__(self, kind: str, value: Any = None):
        self.kind = kind
        self.value = value


def _decode_string(text: str) -> str:
    out = []
    i = 0
    while i < len(text):
        ch = text[i]
        if ch != "\\":
            out.append(ch)
            i += 1
            continue
        i += 1
        esc = text[i]
        simple = {"a": "\a", "b": "\b", "f": "\f", "n": "\n", "r": "\r", "t": "\t", "v": "\v"}
        if esc in simple:
            out.append(simple[esc])
            i += 1
        elif esc == "x":
            out.append(chr(int(text[i + 1:i + 3], 16)))
            i += 3
        elif esc.isdigit():
            digits = esc
            i += 1
            while i < len(text) and len(digits) < 3 and text[i].isdigit():
                digits += text[i]
                i += 1
            out.append(chr(int(digits)))
        else:
            out.append(esc)
            i += 1
    return "".join(out)


def _tokenize_string(text: str, i: int) -> tuple[_Token, int]:
    quote = text[i]
    j = i + 1
    buf = []
    while j < len(text) and text[j] != quote:
        if text[j] == "\\":
            buf.append(text[j])
            j += 1
        buf.append(text[j])
        j += 1
    return _Token("string", _decode_string("".join(buf))), j + 1


def _tokenize_number(text: str, i: int) -> tuple[_Token, int]:
    j = i + 1
    while j < len(text) and (text[j].isdigit() or text[j] in ".eE+-"):
        if text[j] in "+-" and text[j - 1] not in "eE":
            break
        j += 1
    raw = text[i:j]
    value = float(raw) if any(c in raw for c in ".eE") else int(raw)
    return _Token("number", value), j


def _tokenize_ident(text: str, i: int) -> tuple[_Token, int]:
    j = i + 1
    while j < len(text) and (text[j].isalnum() or text[j] == "_"):
        j += 1
    ident = text[i:j]
    if ident != "function":
        return _Token("ident", ident), j
    end = text.find("end", j)
    return _Token("function"), end + 3 if end != -1 else len(text)


def _starts_number(text: str, i: int) -> bool:
    ch = text[i]
    if ch.isdigit():
        return True
    return ch == "-" and i + 1 < len(text) and (text[i + 1].isdigit() or text[i + 1] == ".")


def _tokenize(text: str) -> list[_Token]:
    tokens: list[_Token] = []
    i = 0
    while i < len(text):
        ch = text[i]
        if ch.isspace():
            i += 1
        elif text.startswith("--[[", i):
            end = text.find("]]", i)
            i = end + 2 if end != -1 else len(text)
        elif ch in "{}[]=,;":
            tokens.append(_Token(ch))
            i += 1
        elif ch in "\"'":
            token, i = _tokenize_string(text, i)
            tokens.append(token)
        elif _starts_number(text, i):
            token, i = _tokenize_number(text, i)
            tokens.append(token)
        elif ch.isalpha() or ch == "_":
            token, i = _tokenize_ident(text, i)
            tokens.append(token)
        else:
            raise ValueError(f"unexpected character {ch!r} at {i}")
    return tokens


class _Parser:
    def __init__(self, tokens: list[_Token]):
        self.tokens = tokens
        self.pos = 0

    def parse(self) -> Any:
        return self.value()

    def value(self) -> Any:
        tok = self.tokens[self.pos]
        if tok.kind in ("string", "number"):
            self.pos += 1
            return tok.value
        if tok.kind == "ident":
            self.pos += 1
            values = {"true": True, "false": False, "nil": None}
            if tok.value in values:
                return values[tok.value]
            raise ValueError(f"unexpected identifier {tok.value!r}")
        if tok.kind == "function":
            self.pos += 1
            return "<function>"
        if tok.kind == "{":
            return self.table()
        raise ValueError(f"unexpected token {tok.kind!r}")

    def key(self) -> Any:
        tok = self.tokens[self.pos]
        nxt = self.tokens[self.pos + 1]
        if tok.kind in ("ident", "string") and nxt.kind == "=":
            self.pos += 2
            return tok.value
        if tok.kind == "[":
            self.pos += 1
            key = self.value()
            self.pos += 2
            return key
        return None

    def table(self) -> dict[Any, Any]:
        self.pos += 1
        table: dict[Any, Any] = {}
        index = 1
        while self.tokens[self.pos].kind != "}":
            key = self.key()
            if key is not None:
                table[key] = self.value()
            else:
                table[index] = self.value()
                index += 1
            if self.tokens[self.pos].kind in (",", ";"):
                self.pos += 1
        self.pos += 1
        return table


def parse(text: str) -> Any:
    return _Parser(_tokenize(text)).parse()


def walk(node: Any) -> Iterator[dict[str, Any]]:
    if not isinstance(node, dict):
        return
    yield node
    for value in node.values():
        if isinstance(value, dict):
            yield from walk(value)


def bounds(node: dict[str, Any]) -> Rect | None:
    dimen = node.get("dimen")
    if not isinstance(dimen, str):
        return None
    parts = dimen.split("+")
    if len(parts) != 3 or "x" not in parts[0]:
        return None
    w, h = parts[0].split("x", 1)
    try:
        return Rect(x=int(parts[1]), y=int(parts[2]), width=int(w), height=int(h))
    except ValueError:
        return None


def windows(tree: Any) -> list[dict[str, Any]]:
    if not isinstance(tree, dict):
        return []
    result: list[dict[str, Any]] = []
    i = 1
    while i in tree:
        entry = tree[i]
        widget = entry.get("widget") if isinstance(entry, dict) else None
        if isinstance(widget, dict):
            result.append(widget)
        i += 1
    return result


def top_window(tree: Any) -> dict[str, Any] | None:
    wins = windows(tree)
    return wins[0] if wins else None


def _pick(nodes: list[dict[str, Any]]) -> dict[str, Any] | None:
    best: dict[str, Any] | None = None
    best_area = -1
    fallback: dict[str, Any] | None = None
    for node in nodes:
        if fallback is None:
            fallback = node
        rect = bounds(node)
        if rect is None:
            continue
        area = rect.width * rect.height
        if area > best_area:
            best = node
            best_area = area
    return best if best is not None else fallback


def find_text(tree: Any, text: str, exact: bool = False) -> dict[str, Any] | None:
    found: list[dict[str, Any]] = []
    for node in walk(tree):
        value = node.get("text")
        if isinstance(value, str) and (value.strip() == text.strip() if exact else text in value):
            found.append(node)
    return _pick(found)


def find_icon(tree: Any, icon: str) -> dict[str, Any] | None:
    found = [node for node in walk(tree) if node.get("icon") == icon]
    return _pick(found)


def find_editable(tree: Any) -> dict[str, Any] | None:
    return _pick([node for node in walk(tree) if node.get("is_text_editable")])


def list_items(tree: Any) -> list[dict[str, Any]]:
    items: list[tuple[int, int, dict[str, Any]]] = []
    for node in walk(tree):
        rect = bounds(node)
        entry = node.get("entry")
        if (
            isinstance(node.get("text"), str)
            and "idx" in node
            and isinstance(entry, dict)
            and entry.get("select_enabled") is not False
            and rect is not None
        ):
            manga = entry.get("manga")
            if isinstance(manga, dict) and set(manga) == {"callback"}:
                continue
            items.append((rect.y, rect.x, node))
    items.sort(key=lambda entry: (entry[0], entry[1]))
    return [node for _, _, node in items]
