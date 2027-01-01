import copy
import importlib.util
import json
import pathlib
import subprocess
import unittest

path = pathlib.Path(__file__).resolve().parents[2] / "services/notifications/github_notification_feed.py"
spec = importlib.util.spec_from_file_location("feed", path)
feed = importlib.util.module_from_spec(spec)
spec.loader.exec_module(feed)
DATE = "Thu, 25 Oct 2012 15:16:27 GMT"
ROW = {"id":"123", "unread":True, "updated_at":"2027-01-01T12:00:00Z",
       "repository":{"full_name":"fixture/repo","private":True,"description":"DO NOT KEEP"},
       "subject":{"title":"Actual fixture issue","type":"Issue","url":"https://api.github.com/repos/fixture/repo/issues/8","latest_comment_url":"https://private.invalid"},
       "reason":"mention"}


def reply(status, headers=(), body=None):
    raw = ("HTTP/2 %d\r\n" % status + "".join(k+": "+v+"\r\n" for k,v in headers)+"\r\n").encode()
    if body is not None:
        raw += json.dumps(body).encode()
    return subprocess.CompletedProcess([],0 if status==200 else 1,raw)


class Fixture:
    def __init__(self, response, accounts=("42","42")):
        self.response=response
        self.accounts=iter(accounts)
        self.calls=[]
    def __call__(self, args):
        self.calls.append(args)
        if args[0]=="user":
            return subprocess.CompletedProcess([],0,next(self.accounts).encode())
        return self.response


class FeedTests(unittest.TestCase):
    def test_200_exact_minimized(self):
        invalid = copy.deepcopy(ROW)
        invalid["subject"]["url"]="https://evil.invalid/repos/fixture/repo/issues/8"
        mock=Fixture(reply(200,[("Last-Modified",DATE),("X-Poll-Interval","180"),("Link",'<x>; rel="next"')],[ROW,invalid]))
        got=feed.observe("",DATE,mock,now=1)
        self.assertEqual(got["status"],"READY")
        self.assertEqual(got["seconds"],180)
        self.assertEqual(got["modified"],DATE)
        self.assertEqual(got["unsupported"],1)
        self.assertTrue(got["limited"])
        self.assertEqual(got["items"],[dict(thread="123",updated=ROW["updated_at"],repository="fixture/repo",title="Actual fixture issue",kind="Issue",number=8,reason="mention")])
        self.assertNotIn("If-Modified-Since",str(mock.calls))
        self.assertNotIn("DO NOT KEEP",str(got))
    def test_304_conditional_server_interval(self):
        mock=Fixture(reply(304,[("X-Poll-Interval","90")]))
        got=feed.observe("42",DATE,mock,now=1)
        self.assertEqual(got["status"],"NOT MODIFIED")
        self.assertEqual(got["items"],[])
        self.assertEqual(got["seconds"],90)
        self.assertEqual(got["modified"],DATE)
        self.assertIn("If-Modified-Since: "+DATE,mock.calls[1])
    def test_backoff_and_scope(self):
        for status in (401,403,429):
            mock=Fixture(reply(status,[("Retry-After","600"),("X-RateLimit-Remaining","0"),("X-RateLimit-Reset","1000")]))
            got=feed.observe("42",DATE,mock,now=10)
            self.assertGreaterEqual(got["seconds"],600 if status==401 else 991)
            self.assertEqual(got["items"],[])
            self.assertEqual(len(mock.calls),2)
    def test_account_switch_no_read_or_publish(self):
        mock=Fixture(reply(200,body=[ROW]),accounts=("77",))
        self.assertEqual(feed.observe("42",DATE,mock)["status"],"ACCOUNT CHANGED // RE-ENABLE")
        self.assertEqual(len(mock.calls),1)
        mock=Fixture(reply(200,body=[ROW]),accounts=("42","77"))
        self.assertEqual(feed.observe("42",DATE,mock)["items"],[])
    def test_invalid_rows_and_injection(self):
        for field,value in (("url","https://api.github.com/repos/fixture/repo/issues/8?x=y"),("title",""),("type","Commit")):
            row=copy.deepcopy(ROW);row["subject"][field]=value
            self.assertIsNone(feed.normalize(row))
        self.assertEqual(feed.http_date(DATE+"\r\nAuthorization: injected"),"")
        self.assertEqual(feed.observe("42","",Fixture(reply(200,body=[ROW]*51)))["items"],[])

if __name__=="__main__": unittest.main()
