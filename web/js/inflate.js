// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Robert Boettcher
//
// RFC 1951 inflate (stored, fixed, and dynamic Huffman).
// The approach is the one in colony4x (MIT, Robert Boettcher):
// DecompressionStream("deflate-raw") when the browser has it,
// otherwise this inflater.
const MegacorpInflate = (() => {
  let path = "none";

  async function inflateRaw(bytes) {
    if (typeof DecompressionStream === "function") {
      try {
        const stream = new DecompressionStream("deflate-raw");
        const out = await new Response(
          new Blob([bytes]).stream().pipeThrough(stream)
        ).arrayBuffer();
        path = "DecompressionStream";
        return new Uint8Array(out);
      } catch (err) {
        /* The browser stream rejected this block. Use ours. */
      }
    }
    path = "built-in";
    return inflateJS(bytes);
  }

  function inflateJS(src) {
    let pos = 0;
    let bit = 0;
    let out = new Uint8Array(Math.max(1024, src.length * 4));
    let n = 0;
    const need = (k) => {
      if (n + k <= out.length) {
        return;
      }
      let m = out.length * 2;
      while (m < n + k) {
        m *= 2;
      }
      const grown = new Uint8Array(m);
      grown.set(out.subarray(0, n));
      out = grown;
    };
    const bits = (k) => {
      let v = 0;
      for (let i = 0; i < k; i += 1) {
        if (pos >= src.length) {
          throw new Error("inflate: input ends early");
        }
        v |= ((src[pos] >> bit) & 1) << i;
        bit += 1;
        if (bit === 8) {
          bit = 0;
          pos += 1;
        }
      }
      return v;
    };
    function table(lengths) {
      const count = new Uint16Array(16);
      const offs = new Uint16Array(16);
      const sym = new Uint16Array(lengths.length);
      for (const l of lengths) {
        count[l] += 1;
      }
      count[0] = 0;
      for (let i = 1; i < 16; i += 1) {
        offs[i] = offs[i - 1] + count[i - 1];
      }
      for (let s = 0; s < lengths.length; s += 1) {
        if (lengths[s]) {
          sym[offs[lengths[s]]] = s;
          offs[lengths[s]] += 1;
        }
      }
      return { count, sym };
    }
    function decode(tb) {
      let code = 0;
      let first = 0;
      let index = 0;
      for (let len = 1; len < 16; len += 1) {
        code |= bits(1);
        const c = tb.count[len];
        if (code - c < first) {
          return tb.sym[index + (code - first)];
        }
        index += c;
        first += c;
        first <<= 1;
        code <<= 1;
      }
      throw new Error("inflate: bad code");
    }
    const lengthBase = [
      3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
      35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258
    ];
    const lengthExtra = [
      0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
      3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0
    ];
    const distBase = [
      1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129,
      193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097,
      6145, 8193, 12289, 16385, 24577
    ];
    const distExtra = [
      0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6,
      7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13
    ];
    let fixedL = null;
    let fixedD = null;
    let last = 0;
    do {
      last = bits(1);
      const type = bits(2);
      if (type === 0) {
        if (bit) {
          bit = 0;
          pos += 1;
        }
        if (pos + 4 > src.length) {
          throw new Error("inflate: stored header");
        }
        const len = src[pos] | (src[pos + 1] << 8);
        pos += 4;
        if (pos + len > src.length) {
          throw new Error("inflate: stored data");
        }
        need(len);
        out.set(src.subarray(pos, pos + len), n);
        n += len;
        pos += len;
        continue;
      }
      let lit;
      let dist;
      if (type === 1) {
        if (!fixedL) {
          const lengths = new Uint8Array(288);
          lengths.fill(8, 0, 144);
          lengths.fill(9, 144, 256);
          lengths.fill(7, 256, 280);
          lengths.fill(8, 280, 288);
          fixedL = table(lengths);
          fixedD = table(new Uint8Array(30).fill(5));
        }
        lit = fixedL;
        dist = fixedD;
      } else if (type === 2) {
        const hl = bits(5) + 257;
        const hd = bits(5) + 1;
        const hc = bits(4) + 4;
        const order = [
          16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15
        ];
        const cl = new Uint8Array(19);
        for (let i = 0; i < hc; i += 1) {
          cl[order[i]] = bits(3);
        }
        const ct = table(cl);
        const lens = new Uint8Array(hl + hd);
        for (let i = 0; i < hl + hd;) {
          const s = decode(ct);
          if (s < 16) {
            lens[i] = s;
            i += 1;
          } else {
            let rep = 0;
            let val = 0;
            if (s === 16) {
              if (!i) {
                throw new Error("inflate: repeat");
              }
              val = lens[i - 1];
              rep = 3 + bits(2);
            } else if (s === 17) {
              rep = 3 + bits(3);
            } else {
              rep = 11 + bits(7);
            }
            while (rep) {
              lens[i] = val;
              i += 1;
              rep -= 1;
            }
          }
        }
        lit = table(lens.subarray(0, hl));
        dist = table(lens.subarray(hl));
      } else {
        throw new Error("inflate: bad block type");
      }
      for (;;) {
        const s = decode(lit);
        if (s < 256) {
          need(1);
          out[n] = s;
          n += 1;
        } else if (s === 256) {
          break;
        } else {
          const li = s - 257;
          if (li >= 29) {
            throw new Error("inflate: bad length");
          }
          const len = lengthBase[li] + bits(lengthExtra[li]);
          const di = decode(dist);
          if (di >= 30) {
            throw new Error("inflate: bad distance");
          }
          const distance = distBase[di] + bits(distExtra[di]);
          if (distance > n) {
            throw new Error("inflate: distance too far");
          }
          need(len);
          for (let i = 0; i < len; i += 1, n += 1) {
            out[n] = out[n - distance];
          }
        }
      }
    } while (!last);
    path = "built-in";
    return out.subarray(0, n);
  }

  return { inflateRaw, inflateJS, path: () => path };
})();
window.MegacorpInflate = MegacorpInflate;
