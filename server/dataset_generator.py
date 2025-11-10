
import random

import globals as g

random.seed(42)



def gen_data_spatial_anchors():
    data = g.load(filename='data/train/navigation.json')
    lines = []
    for conv in data:
        for idx, t in enumerate(conv['turns']):
            if 'usr' not in t:
                continue
            st = conv['turns'][idx+1] # system turn
            lines.append(
                '{} {} {} '.format(g.BOS, g.ROT, t['rot']) +
                '{} {} '.format(g.WALK, t['walk']) +
                '{} {} '.format(g.USR, t['usr']) +
                '{} {} '.format(g.UINT, t['intent']) +
                '{} {} '.format(g.UACT, t['act']) +
                '{} {} '.format(g.USLT, t['slot']) +
                '{} {} '.format(g.UVAL, t['value']) +
                '{} {} '.format(g.API, t['api']) +
                '{} {} '.format(g.SINT, st['intent']) +
                '{} {} '.format(g.SACT, st['act']) +
                '{} {} '.format(g.SSLT, st['slot']) +
                '{} {} '.format(g.SVAL, st['value']) +
                '{} {} {}\n'.format(g.SYS, st['sys'], g.EOS))
    g.save_txt('data/train/navigation.txt', lines)


if __name__ == '__main__':
    gen_data_spatial_anchors()
    quit()