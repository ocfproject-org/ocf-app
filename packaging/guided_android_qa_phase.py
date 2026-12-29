# SPDX-License-Identifier: Apache-2.0
"""Locate the actual Flutter phase caption inside its owned scroll viewport."""
import re
PACKAGE='org.ocfproject.ocf.preview'
PLAY_PACKAGE='org.ocfproject.ocf'
PACKAGE_SCOPE=frozenset((PACKAGE,PLAY_PACKAGE))
PHASES=frozenset(('Begin at the heart center','Expand around the body',
                  'Let the field circulate','Keep the sphere established',
                  'Draw the sphere back toward the heart','Rest at the heart center'))

def labels(node):
    return '\n'.join(filter(None,(node.get('text'),node.get('content-desc')))).splitlines()

def rectangle(node):
    vals=list(map(int,re.findall(r'\d+',node.get('bounds',''))))
    return vals if len(vals)==4 and vals[2]>vals[0] and vals[3]>vals[1] else None

def require_package(package):
    if package not in PACKAGE_SCOPE:
        raise ValueError('Expected exact selected Preview or Play QA package')

def owned(node,package):
    return node.get('package')==package and not node.get('_in_web') and rectangle(node) is not None

def visible_phases(rows,*,package=PACKAGE):
    require_package(package)
    return sorted({label for n in rows if owned(n,package) for label in labels(n) if label in PHASES})

def phase_scroll_gesture(rows,*,package=PACKAGE):
    require_package(package)
    # The audio position/header is outside this scroll view. Only use the
    # actual Flutter controls panel intersecting the disabled guide thumb.
    # Never swipe the native WebView, audio scrubber, or arbitrary content.
    guides=[n for n in rows if owned(n,package) and n.get('enabled')=='false'
            and n.get('class') in ('android.view.View','android.widget.SeekBar')
            and re.fullmatch(r'\d+%,\s*\d+:\d{2}',n.get('content-desc',''))]
    if len(guides)!=1:return None
    gx1,gy1,gx2,gy2=rectangle(guides[0])
    panels=[]
    for n in rows:
        if not owned(n,package) or n.get('class')!='android.widget.ScrollView' or n.get('scrollable')!='true':continue
        x1,y1,x2,y2=rectangle(n)
        if min(x2,gx2)>max(x1,gx1) and min(y2,gy2)>max(y1,gy1):
            panels.append((x1,y1,x2,y2))
    if len(panels)!=1:return None
    x1,y1,x2,y2=panels[0]
    width,height=x2-x1,y2-y1
    if width<100 or height<200:return None
    # Drag down in the lower half of the real Flutter panel, well away from
    # the disabled phase thumb at its top. This exposes its preceding caption.
    x=round(x1+width*.10)
    start=round(y1+height*.45)
    end=round(y1+height*.85)
    if gy1<=start<=gy2 or gy1<=end<=gy2:return None
    return x,start,x,end
