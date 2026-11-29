"""K-Pax shared shell: preserve server forms and X-Plm rendering."""
import ast
import html
from html.parser import HTMLParser
from pathlib import Path
import re
import types
import unittest

import kpax_templates

ROOT=Path(__file__).parent


def make_page(source, xplm=False):
    node=next(n for n in ast.parse(source).body if isinstance(n,ast.FunctionDef) and n.name=='page')
    env=dict(html=html,re=re,kpax_templates=kpax_templates,
        public_head=lambda *args:'<meta name="robots" content="index">',
        is_xplm=lambda:xplm,update_ticker_html=lambda:'OLD-TICKER',
        KALEID_SCRIPT='OLD-KALEID',KPAX_HEAD='OLD-KPAX-CSS',XPLM_HEAD='XPLM-HEAD',
        FAQ_FAB='<a href="/faq">FAQ</a>',
        xplm_templates=types.SimpleNamespace(header=lambda **kw:'<header>XPLM-HEADER</header>'))
    exec(compile(ast.Module(body=[node],type_ignores=[]),'<page>','exec'),env)
    return env['page']


class Controls(HTMLParser):
    def __init__(self,source):
        super().__init__();self.controls=[];self.ids=[];self.feed(source)
    def handle_starttag(self,tag,attrs):
        attrs=dict(attrs)
        if tag in ('form','input','select','textarea','button'):self.controls.append((tag,attrs))
        if attrs.get('id'):self.ids.append(attrs['id'])


class SpacePageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source=(ROOT/'panel.py').read_text(encoding='utf-8')
        cls.page=staticmethod(make_page(cls.source))

    def render(self,body='',**kwargs):
        status,kind,document=self.page('K-Pax — тест',body,**kwargs)
        self.assertEqual(kind,'text/html; charset=utf-8')
        return status,document.decode()

    def test_public_page_has_shared_style_without_legacy(self):
        _,document=self.render('<h1>Оплата</h1>',landing=True,buy=False)
        self.assertIn('kp-unified-public',document)
        self.assertIn('#05080c',document)
        self.assertIn('data:image/jpeg;base64,',document)
        self.assertIn('href="/faq"',document)
        for old in ('OLD-TICKER','OLD-KALEID','OLD-KPAX-CSS','id="kpax-space"'):
            self.assertNotIn(old,document)
        self.assertNotIn('adminnav',document.split('</style>')[1])

    def test_form_fields_and_scripts_unchanged(self):
        body='''<h1>Подтверждение</h1><form method="post" action="/verify">
        <input name="token" type="hidden" value="TEST_ONLY"><input id="code" name="code" required>
        <input name="company" tabindex="-1"><button type="submit">Проверить</button></form>
        <script>const t = "literal {body} [[CONTACT]]";</script>'''
        _,document=self.render(body)
        self.assertIn(body,document)
        self.assertEqual(Controls(body).controls,Controls(document).controls)

    def test_admin_nav_moves_without_adding_permissions(self):
        nav="<nav class='adminnav'><a class='on' href='/admin/users'>Участники</a></nav>"
        body=nav+"<p class='err'>Настройте 2FA</p><h1>Участники</h1>"
        _,document=self.render(body,wide=True)
        visible=document.split('</style>')[1]
        self.assertIn('kp-unified-admin',visible)
        self.assertIn('space-sidebar',visible)
        self.assertEqual(visible.count("href='/admin/users'"),1)
        self.assertNotIn('/admin/2fa',visible)
        self.assertIn("<p class='err'>Настройте 2FA</p>",visible)
        self.assertIn("class='on'",visible)

    def test_admin_empty_and_404_render(self):
        status,document=self.render('<p>Аккаунт не найден.</p>',wide=True,status=404)
        self.assertEqual(status,404)
        self.assertIn('space-console-no-nav',document)
        self.assertIn('Аккаунт не найден.',document)

    def test_login_preserves_password_and_totp(self):
        body='''<form method="post" action="/admin/login"><input name="username" autocomplete="username">
        <input name="password" type="password" autocomplete="current-password"><input name="code" maxlength="7">
        <button>Войти</button></form>'''
        status,document=self.render(body,status=401)
        self.assertEqual(status,401)
        self.assertIn('kp-unified-auth',document)
        self.assertIn('<h1>Вход в управление</h1>',document)
        self.assertEqual(Controls(body).controls,Controls(document).controls)

    def test_qr_and_modals_keep_markup(self):
        body='''<div class="qrwrap"><svg viewBox="0 0 20 20"><path fill="#000" d="M0 0h5v5Z"/></svg></div>
        <div id="delete-modal" class="modal" hidden><div class="sheet"><form method="post" action="/admin/delete">
        <input type="hidden" name="public_id" value="TEST"><button class="danger">Удалить</button></form></div></div>'''
        _,document=self.render(body,wide=True)
        self.assertIn(body,document)
        parser=Controls(document)
        self.assertEqual(len(parser.ids),len(set(parser.ids)))
        self.assertIn('[hidden]{display:none!important}',document)

    def test_title_escaped_and_body_literal(self):
        _,_,data=self.page('<script>bad()</script>','<p>[[PUBLIC_HEAD]] {title}</p>')
        document=data.decode()
        self.assertIn('<title>&lt;script&gt;bad()&lt;/script&gt;</title>',document)
        self.assertIn('<p>[[PUBLIC_HEAD]] {title}</p>',document)

    def test_index_head_is_preserved(self):
        _,document=self.render('<h1>FAQ</h1>',index=True,description='Description',canonical='https://k-pax.space/faq')
        self.assertIn('<meta name="robots" content="index">',document)


if __name__=='__main__':unittest.main()
