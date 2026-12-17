"""Use the original selector tests and detail hand tests on the form preview."""
from pathlib import Path
from playwright.sync_api import sync_playwright

folder = Path(__file__).resolve().parent
if __name__ == '__main__':
    with sync_playwright() as pw:
        browser = pw.chromium.launch(args=['--enable-unsafe-swiftshader'])
        p = browser.new_page(offline=True)
        p.goto((folder / 'index.html').as_uri())
        p.click('#pause')
        print("Lower body", p.evaluate((folder / "check-legs.js").read_text()))
        result = p.evaluate((folder / 'check-motion.js').read_text())
        assert len(result['poses']) == 40
        print('40 poses / 2010 trajectory samples',result['ranges'])
        browser.close()
    test = folder.parent / 'detail' / 'verify.py'
    exec(compile(test.read_text(),str(test),'exec'),{'__file__':__file__})
