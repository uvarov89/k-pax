"""Approved landing fidelity and server-home integration, no live requests."""
import ast
import hashlib
import html
from html.parser import HTMLParser
from pathlib import Path
import re
import types
import unittest

import kpax_templates


ROOT = Path(__file__).parent
BASELINE_FUNCTIONS_SHA256 = 'c97501bf813817939e4032aa17f75650f8220554187251d10b734db0252392dc'
EXPECTED_XPLM_OUTPUT = (('K-Pax', 'XPLM sample@example.org<div id="ref-modal"></div><div id="gift-modal"></div>', 200), {'landing': True, 'home': True, 'index': True, 'description': 'Description', 'canonical': 'https://k-pax.space/', 'json_ld': '{}', 'faq_fab': True})


def load_home(source, brand=False, **overrides):
    node = next(n for n in ast.parse(source).body
                if isinstance(n, ast.FunctionDef) and n.name == 'home')
    env = dict(html=html, kpax_templates=kpax_templates,
               xplm_templates=types.SimpleNamespace(HOME='XPLM {contact}'),
               is_xplm=lambda: brand,
               referral_code=lambda value: value,
               referrer_exists=lambda value: bool(value),
               resolve_partner=lambda value: value,
               public_head=lambda *args: '<meta name="robots" content="index, follow">',
               seo_json_ld=lambda: '{}',
               SITE='https://k-pax.space', HOME_TITLE='K-Pax', HOME_DESC='Description',
               APPS_HINT='Apps', WINDOWS_APP_URL='/download/windows',
               ANDROID_APP_URL='/download/android', XPLM_WINDOWS_APP_URL='xp-win',
               XPLM_ANDROID_APP_URL='xp-android',
               REFERRAL_MODAL='<div id="ref-modal"></div>',
               GIFT_MODAL='<div id="gift-modal"></div>',
               page=lambda *a, **kw: (a, kw))
    env.update(overrides)
    exec(compile(ast.Module(body=[node], type_ignores=[]), '<home>', 'exec'), env)
    return env['home']


class Forms(HTMLParser):
    def __init__(self, source):
        super().__init__()
        self.forms=[]; self.ids=[]
        self.feed(source)
    def handle_starttag(self, tag, attrs):
        attrs=dict(attrs)
        if 'id' in attrs: self.ids.append(attrs['id'])
        if tag=='form': self.forms.append(attrs)


class SpaceHomeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source=(ROOT/'panel.py').read_text(encoding='utf-8')
        cls.home=staticmethod(load_home(cls.source))

    def render(self, **kwargs):
        status, kind, body=self.home(**kwargs)
        self.assertEqual(kind, 'text/html; charset=utf-8')
        return status, body.decode()

    def test_approved_styles_and_background_are_exact(self):
        status, document=self.render(index=True)
        self.assertEqual(status, 200)
        style=re.search(r'<style>(.*?)</style>', document, re.S).group(1)
        self.assertEqual(hashlib.sha256(style.encode()).hexdigest(),
                         kpax_templates.SPACE_STYLE_SHA256)
        self.assertIn('data:image/jpeg;base64,', style)
        self.assertNotIn('/assets/kpax.css', document)
        self.assertNotIn('id="kpax-space"', document)
        self.assertEqual(document.lower().count('<!doctype html>'), 1)
        self.assertIn('На связи.<br>В своём<br>пространстве.', document)

    def test_signup_captcha_referral_partner_and_downloads(self):
        _, document=self.render(index=True, ref='friend', partner='partner',
                               captcha_q='3 + 4', captcha_token='signed')
        self.assertIn('action="/signup"', document)
        self.assertIn('name="company"', document)
        self.assertIn('name="captcha_token" value="signed"', document)
        self.assertIn('name="ref" value="friend"', document)
        self.assertIn('name="p" value="partner"', document)
        self.assertIn('href="/download/windows"', document)
        self.assertIn('href="/download/android"', document)
        self.assertNotIn('[[', document)

    def test_errors_escape_and_reopen_signup(self):
        status, document=self.render(error='<unsafe>', contact='x"<@example.org')
        self.assertEqual(status, 400)
        self.assertIn('&lt;unsafe&gt;', document)
        self.assertIn('x&quot;&lt;@example.org', document)
        self.assertIn("location.hash==='#start'||true", document)

    def test_restore_preserves_email_resend(self):
        _, document=self.render(restore='email', contact='user@example.org')
        self.assertIn('id=\'resend-mail\'', document)
        self.assertNotIn('type="submit">Получить ссылку', document)
        self.assertIn("location.hash==='#start'||true", document)

    def test_promo_preserved_and_visible_on_error(self):
        status, document=self.render(promo_error='Bad promo',promo_code='TEST')
        self.assertEqual(status,400)
        self.assertIn('action="/promo"',document)
        self.assertIn('value="TEST"',document)
        self.assertIn('if(true){openSignup();promoDetails.open=true;}',document)

    def test_unique_ids_and_payment_links(self):
        _, document=self.render()
        parser=Forms(document)
        self.assertEqual(len(parser.ids),len(set(parser.ids)))
        self.assertIn('<a href="/pay">Продлить ↗</a>',document)
        self.assertIn('id="open-ref"',document)
        self.assertIn('id="open-gift"',document)

    def test_xplm_home_uses_unchanged_path(self):
        args=dict(index=True,contact='sample@example.org',ref='ref')
        self.assertEqual(load_home(self.source,True)(**args),
                         EXPECTED_XPLM_OUTPUT)

    def test_all_other_panel_functions_unchanged(self):
        changed=ast.parse(self.source)
        def without_home(tree):
            return [ast.dump(n,include_attributes=False) for n in tree.body
                    if not isinstance(n,ast.FunctionDef) or n.name!='home']
        digest=hashlib.sha256('\n'.join(without_home(changed)).encode()).hexdigest()
        self.assertEqual(digest,BASELINE_FUNCTIONS_SHA256)

    def test_user_tokens_not_evaluated_recursively(self):
        _,document=self.render(contact='[[NOTE]]@example.org',notice='secret')
        self.assertIn('value="[[NOTE]]@example.org"',document)


if __name__=='__main__': unittest.main()
