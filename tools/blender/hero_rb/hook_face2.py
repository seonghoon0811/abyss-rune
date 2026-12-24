exec(open('/tmp/rb/geo11.py').read())
if os.environ.get('TPS'): exec(open('/tmp/rb/tps.py').read())
if os.environ.get('HAIR') is not None: exec(open('/tmp/rb/hair_m1.py').read())
