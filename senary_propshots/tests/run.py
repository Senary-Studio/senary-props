"""Teste le studio photo avec un faux ZexM : uv run --with lupa python tests/run.py"""
import json, pathlib
from lupa.lua54 import LuaRuntime
root = pathlib.Path(__file__).resolve().parent.parent
lua = LuaRuntime(unpack_returned_tuples=True, encoding='latin-1')

def to_py(v):
    if hasattr(v, 'items') and not isinstance(v, dict):
        keys = list(v.keys())
        if keys == list(range(1, len(keys) + 1)): return [to_py(v[k]) for k in keys]
        return {str(k): to_py(x) for k, x in v.items()}
    return v
def to_lua(v):
    if isinstance(v, dict): return lua.table_from({k: to_lua(x) for k, x in v.items()})
    if isinstance(v, list): return lua.table_from([to_lua(x) for x in v])
    return v
g = lua.globals()
g.py_encode = lambda v: json.dumps(to_py(v))
g.py_decode = lambda s: to_lua(json.loads(s))
g.read_source = lambda n: (root / n).read_bytes().decode('latin-1')
lua.execute((root / 'tests' / 'fake.lua').read_bytes().decode('latin-1'))
