"""Monta o Real-ESRGAN anime (RRDBNet 6 blocos, x4) em ONNX a partir do .pth oficial, sem PyTorch.
Uso: python3 tools/sr_build.py modelo.pth saida.onnx"""
import sys, zipfile, pickle, collections
import numpy as np
import onnx
from onnx import helper, TensorProto, numpy_helper

def load_pth(path):
    z = zipfile.ZipFile(path)
    root = z.namelist()[0].split('/')[0]
    class Storage:
        def __init__(self, dtype): self.dtype = dtype
    dtypes = {'FloatStorage': np.float32, 'HalfStorage': np.float16, 'DoubleStorage': np.float64, 'LongStorage': np.int64}
    class U(pickle.Unpickler):
        def find_class(self, mod, name):
            if name in dtypes: return Storage(dtypes[name])
            if name == '_rebuild_tensor_v2':
                def rb(storage, off, size, stride, *a):
                    n = int(np.prod(size)) if size else 1
                    arr = storage[off: off + max(1, (np.array(size) - 1) @ np.array(stride) + 1 if size else 1)]
                    return np.lib.stride_tricks.as_strided(arr, shape=size, strides=[s * arr.itemsize for s in stride]).copy()
                return rb
            if name == 'OrderedDict': return collections.OrderedDict
            if mod.startswith('torch'): return lambda *a, **k: None
            return super().find_class(mod, name)
        def persistent_load(self, pid):
            _, st, key, loc, numel = pid
            raw = z.read(f'{root}/data/{key}')
            return np.frombuffer(raw, dtype=st.dtype)
    d = U(z.open(f'{root}/data.pkl')).load()
    for k in ('params_ema', 'params'):
        if isinstance(d, dict) and k in d: return d[k]
    return d

W = load_pth(sys.argv[1])
nodes, inits = [], []
cnt = [0]
def name(p): cnt[0] += 1; return f'{p}_{cnt[0]}'
def conv(x, key, act=True):
    w = W[key + '.weight'].astype(np.float32); b = W[key + '.bias'].astype(np.float32)
    wn, bn = key + '.w', key + '.b'
    inits.append(numpy_helper.from_array(w, wn)); inits.append(numpy_helper.from_array(b, bn))
    y = name('conv')
    nodes.append(helper.make_node('Conv', [x, wn, bn], [y], pads=[1, 1, 1, 1], kernel_shape=[3, 3]))
    if act:
        z = name('lrelu'); nodes.append(helper.make_node('LeakyRelu', [y], [z], alpha=0.2)); return z
    return y
def add(a, b):
    y = name('add'); nodes.append(helper.make_node('Add', [a, b], [y])); return y
def scale(a, k):
    kn = name('k'); inits.append(numpy_helper.from_array(np.array(k, dtype=np.float32), kn))
    y = name('mul'); nodes.append(helper.make_node('Mul', [a, kn], [y])); return y
def cat(xs):
    y = name('cat'); nodes.append(helper.make_node('Concat', xs, [y], axis=1)); return y
def up2(x):
    sc = name('sc'); inits.append(numpy_helper.from_array(np.array([1, 1, 2, 2], dtype=np.float32), sc))
    y = name('up'); nodes.append(helper.make_node('Resize', [x, '', sc], [y], mode='nearest')); return y
def rdb(x, p):
    x1 = conv(x, p + '.conv1'); x2 = conv(cat([x, x1]), p + '.conv2'); x3 = conv(cat([x, x1, x2]), p + '.conv3')
    x4 = conv(cat([x, x1, x2, x3]), p + '.conv4'); x5 = conv(cat([x, x1, x2, x3, x4]), p + '.conv5', act=False)
    return add(scale(x5, 0.2), x)
nb = len({k.split('.')[1] for k in W if k.startswith('body.')})
feat = conv('input', 'conv_first', act=False)
h = feat
for i in range(nb):
    p = f'body.{i}'
    o = rdb(rdb(rdb(h, p + '.rdb1'), p + '.rdb2'), p + '.rdb3')
    h = add(scale(o, 0.2), h)
h = add(conv(h, 'conv_body', act=False), feat)
h = conv(up2(h), 'conv_up1'); h = conv(up2(h), 'conv_up2')
h = conv(h, 'conv_hr'); out = conv(h, 'conv_last', act=False)
nodes.append(helper.make_node('Identity', [out], ['output']))
g = helper.make_graph(nodes, 'rrdb', [helper.make_tensor_value_info('input', TensorProto.FLOAT, [1, 3, None, None])],
                      [helper.make_tensor_value_info('output', TensorProto.FLOAT, [1, 3, None, None])], inits)
m = helper.make_model(g, opset_imports=[helper.make_opsetid('', 13)])
m.ir_version = 8
onnx.save(m, sys.argv[2])
print('blocos:', nb, 'ok')
