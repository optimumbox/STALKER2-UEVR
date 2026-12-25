# Looks for private traces in files about to be published: check_private.py WORDS_FILE FILE...   (WORDS_FILE: one per line, not published.)
import sys,re,zipfile,io
words=[w.strip().lower() for w in open(sys.argv[1],encoding='utf-8') if w.strip()]
def look(name,b):
    n=0; low=b.lower()
    for w in words:
        for enc in ('utf-8','utf-16-le'):
            for m in re.finditer(re.escape(w.encode(enc)),low):
                n+=1
                if n<=6: s=b[max(0,m.start()-60):m.end()+80]; print('  ',name,'|',w,'|',s.decode('latin-1').replace('\0','')[:140].encode('ascii','replace').decode())
    if n: print(name,n,'found')
    return n
bad=files=0
for f in sys.argv[2:]:
    b=open(f,'rb').read(); files+=1; bad+=look(f,b); at=b.find(b'PK\x03\x04')
    if f.lower().endswith(('.zip','.exe')) and at>=0:
        z=zipfile.ZipFile(io.BytesIO(b[at:] if f.endswith('.zip') else b[at:b.rfind(b'PK\x05\x06')+22]))
        for i in z.namelist(): files+=1; bad+=look(f+'!'+i,z.read(i))
print(files,'files,',bad,'traces'); sys.exit(bad>0)
