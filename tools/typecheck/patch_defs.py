"""Rewrite luck_stdlib's roblox.d.luau into syntax the pinned Luau Analysis version parses."""
import re, sys
s = open(sys.argv[1]).read()
s = re.sub(r'@\[deprecated \{.*?\}\]\s*', '', s, flags=re.S)   # attributes may hold URLs and "]"
s = re.sub(r'@\[?deprecated\]?\s*', '', s)
s = re.sub(r'^(\t+)(?:read|write) ([A-Za-z_])', r'\1\2', s, flags=re.M)
s = re.sub(r'^\s*--.*\n', '', s, flags=re.M)
s = re.sub(r'^declare script: .*$', 'declare script: any', s, flags=re.M)
# antcheck casts typed services itself; mounted containers must stay `any` so children index freely
s = s.replace('function GetService(self, className: string): Instance', 'function GetService(self, className: string): any')
s = re.sub(r'(fromMatrix: \(.*?vZ: Vector3)\b(?!\?)', r'\1?', s)
open(sys.argv[2], 'w').write(s)
