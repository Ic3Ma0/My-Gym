"""Run with python3 tools/catalog/test_support.py in the generator environment."""
import unittest

from support import verify_support


class RenderContracts(unittest.TestCase):
    def test_right_disc_only(self):
        # The raised left leg in the single-leg curl must not touch the disk.
        code = 'single-leg-slider-leg-curl-female'
        report = dict(frames=120, support={'R':dict(min=-.7, max=-.62)},
                      contacts=[[False, {'footR':120}]])
        verify_support(code, report, 'slider')
        for touches in [{'footR':24}, {'footL':120}, {'footR':120,'footL':1}]:
            with self.assertRaises(AssertionError):
                verify_support(code, dict(report, contacts=[[False,touches]]), 'slider')

    def test_each_foot_on_its_own_surface(self):
        for key, frames, gap in [('towel-slide-leg-curl',120,61.52), ('body-saw',102,19.43)]:
            report = dict(frames=frames,
                          support={k:dict(min=-.7,max=-.62) for k in 'LR'},
                          contacts=[[False,{'foot'+k:frames}] for k in 'LR'])
            verify_support(key+'-male', report, 'slider')
            with self.assertRaises(AssertionError):
                verify_support(key+'-male', dict(report,contacts=report['contacts'][::-1]), 'slider')
            for side in 'LR':
                for low,high in [(-.7,gap),(-24.35,0)]:
                    support = {**report['support'], side:dict(min=low,max=high)}
                    with self.assertRaises(AssertionError):
                        verify_support(key+'-male',dict(report,support=support),'slider')

    def test_halo_wrist_and_plates(self):
        code = 'dumbbell-halo-female'
        report = dict(frames=114, contacts=[[False,{'gripL':114,'gripR':114}],
                                          [False,{}],[False,{}]],
                      support={'L':dict(max=37.32),'R':dict(max=40)})
        verify_support(code,report,'-')
        report['support']['R']['max'] = 62.04
        with self.assertRaises(AssertionError):
            verify_support(code,report,'-')
        report['support']['R']['max'] = 40
        report['contacts'][1][1]['gripL'] = 1
        with self.assertRaises(AssertionError):
            verify_support(code,report,'-')


if __name__ == '__main__':
    unittest.main()
