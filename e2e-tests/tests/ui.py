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


def _tokenize(text: str) -> list[_Token]:
    tokens: list[_Token] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch.isspace():
            i += 1
            continue
        if text.startswith("--[[", i):
            end = text.find("]]", i)
            i = end + 2 if end != -1 else n
            continue
        if ch in "{}[]=,;":
            tokens.append(_Token(ch))
            i += 1
            continue
        if ch in "\"'":
            quote = ch
            j = i + 1
            buf = []
            while j < n and text[j] != quote:
                if text[j] == "\\":
                    buf.append(text[j])
                    j += 1
                buf.append(text[j])
                j += 1
            tokens.append(_Token("string", _decode_string("".join(buf))))
            i = j + 1
            continue
        if ch.isdigit() or (ch == "-" and i + 1 < n and (text[i + 1].isdigit() or text[i + 1] == ".")):
            j = i + 1
            while j < n and (text[j].isdigit() or text[j] in ".eE+-"):
                if text[j] in "+-" and text[j - 1] not in "eE":
                    break
                j += 1
            raw = text[i:j]
            tokens.append(_Token("number", float(raw) if any(c in raw for c in ".eE") else int(raw)))
            i = j
            continue
        if ch.isalpha() or ch == "_":
            j = i + 1
            while j < n and (text[j].isalnum() or text[j] == "_"):
                j += 1
            ident = text[i:j]
            i = j
            if ident == "function":
                end = text.find("end", i)
                i = end + 3 if end != -1 else n
                tokens.append(_Token("function"))
            else:
                tokens.append(_Token("ident", ident))
            continue
        raise ValueError(f"unexpected character {ch!r} at {i}")
    return tokens


def parse(text: str) -> Any:
    tokens = _tokenize(text)
    pos = 0

    def parse_value() -> Any:
        nonlocal pos
        tok = tokens[pos]
        if tok.kind == "string":
            pos += 1
            return tok.value
        if tok.kind == "number":
            pos += 1
            return tok.value
        if tok.kind == "ident":
            pos += 1
            if tok.value == "true":
                return True
            if tok.value == "false":
                return False
            if tok.value == "nil":
                return None
            raise ValueError(f"unexpected identifier {tok.value!r}")
        if tok.kind == "function":
            pos += 1
            return "<function>"
        if tok.kind == "{":
            return parse_table()
        raise ValueError(f"unexpected token {tok.kind!r}")

    def parse_table() -> dict[Any, Any]:
        nonlocal pos
        assert tokens[pos].kind == "{"
        pos += 1
        table: dict[Any, Any] = {}
        index = 1
        while tokens[pos].kind != "}":
            tok = tokens[pos]
            nxt = tokens[pos + 1] if pos + 1 < len(tokens) else None
            key = None
            if tok.kind in ("ident", "string") and nxt is not None and nxt.kind == "=":
                key = tok.value
                pos += 2
            elif tok.kind == "[":
                pos += 1
                key = parse_value()
                assert tokens[pos].kind == "]"
                assert tokens[pos + 1].kind == "="
                pos += 2
            if key is not None:
                table[key] = parse_value()
            else:
                table[index] = parse_value()
                index += 1
            if tokens[pos].kind in (",", ";"):
                pos += 1
        pos += 1
        return table

    value = parse_value()
    return value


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
    for node in nodes:
        rect = bounds(node)
        if rect is None:
            continue
        area = rect.width * rect.height
        if area > best_area:
            best = node
            best_area = area
    return best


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


def list_items(tree: Any) -> list[dict[str, Any]]:
    items: list[tuple[int, int, dict[str, Any]]] = []
    for node in walk(tree):
        rect = bounds(node)
        if isinstance(node.get("text"), str) and "post_text" in node and rect is not None:
            items.append((rect.y, rect.x, node))
    items.sort(key=lambda entry: (entry[0], entry[1]))
    return [node for _, _, node in items]


def find_editable(tree: Any) -> dict[str, Any] | None:
    return _pick([node for node in walk(tree) if node.get("is_text_editable")])
