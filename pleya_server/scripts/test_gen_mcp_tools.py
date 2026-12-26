#!/usr/bin/env python3
import unittest
from gen_mcp_tools import generate


def rule(method='GET', path='/items/{id}', access='read'):
    return dict(method=method,path=path,access=access,reason='Fixture classification')


class ToolGenerationTests(unittest.TestCase):
    def test_required_refs_and_closed_read_schema(self):
        spec={'components':{'schemas':{'Id':{'type':'string','format':'uuid'}}},'paths':{
            '/items/{id}':{'get':{'operationId':'getItem','parameters':[
                {'name':'id','in':'path','required':True,'schema':{'$ref':'#/components/schemas/Id'}}]}}}}
        operation,=generate(spec,{'getItem':rule()})
        schema=operation['inputSchema']
        self.assertEqual(schema['required'],['path'])
        self.assertEqual(schema['properties']['path']['required'],['id'])
        self.assertEqual(schema['$defs']['Id']['format'],'uuid')
        self.assertFalse(schema['additionalProperties'])
        self.assertFalse(operation['destructive'])
        self.assertNotIn('confirm',schema['properties'])

    def test_blocked_mutations_and_credentials_have_no_schema(self):
        spec={'paths':{'/users':{'post':{'operationId':'createUser'}}}}
        self.assertEqual(generate(spec,{'createUser':rule('POST','/users','blocked')}),[])

    def test_unknown_get_and_post_fail_closed(self):
        for method in ('get','post'):
            with self.subTest(method=method),self.assertRaisesRegex(AssertionError,'ongeclassificeerde'):
                generate({'paths':{'/future':{method:{'operationId':'future'}}}},{})

    def test_changed_method_or_path_requires_review(self):
        spec={'paths':{'/future':{'get':{'operationId':'future'}}}}
        for value in (rule('POST','/future'),rule('GET','/old')):
            with self.assertRaisesRegex(AssertionError,'verouderd'):generate(spec,{'future':value})

    def test_missing_reason_rejected(self):
        value=rule(path='/future');value['reason']=''
        with self.assertRaisesRegex(AssertionError,'onvolledige'):
            generate({'paths':{'/future':{'get':{'operationId':'future'}}}},{'future':value})

    def test_unsafe_read_classification_rejected(self):
        for op in ({'post':{'operationId':'future'}},{'get':{'operationId':'future','security':[]}}):
            with self.assertRaisesRegex(AssertionError,'onveilige'):
                generate({'paths':{'/future':op}},{'future':rule(next(iter(op)).upper(),'/future')})

    def test_removed_operation_rejected(self):
        with self.assertRaisesRegex(AssertionError,'verwijderde'):generate({'paths':{}},{'old':rule()})

    def test_duplicate_operation_rejected(self):
        with self.assertRaises(AssertionError):
            generate({'paths':{'/a':{'get':{'operationId':'read'}},'/b':{'get':{'operationId':'read'}}}}, {'read':rule(path='/a')})


    def test_prepare_tool_requires_classes_and_key(self):
        spec={'paths':{'/libraries/{id}/scan':{'post':{'operationId':'startScan','parameters':[
            {'name':'id','in':'path','required':True,'schema':{'type':'string'}}]}}}}
        value=rule('POST','/libraries/{id}/scan','prepare');value['classes']=['b']
        operation,=generate(spec,{'startScan':value})
        self.assertEqual(operation['kind'],'prepare')
        self.assertEqual(operation['classes'],['b'])
        self.assertIn('idempotency_key',operation['inputSchema']['required'])
        self.assertFalse(operation['destructive'])
        for classes in (None,[],['d'],['b','b']):
            bad=rule('POST','/libraries/{id}/scan','prepare')
            if classes is not None:bad['classes']=classes
            with self.subTest(classes=classes),self.assertRaisesRegex(AssertionError,'klasse'):
                generate(spec,{'startScan':bad})

    def test_prepare_refused_for_class_d_and_reads(self):
        value=rule('POST','/users','prepare');value['classes']=['c']
        with self.assertRaisesRegex(AssertionError,'klasse D'):
            generate({'paths':{'/users':{'post':{'operationId':'createUser'}}}},{'createUser':value})
        value=rule('GET','/items/{id}','prepare');value['classes']=['a']
        with self.assertRaisesRegex(AssertionError,'onveilige voorbereidtool'):
            generate({'paths':{'/items/{id}':{'get':{'operationId':'getItem'}}}},{'getItem':value})

    def test_control_only_for_execute_and_cancel(self):
        path='/management/operations/{operation_id}/approve'
        with self.assertRaisesRegex(AssertionError,'besturing'):
            generate({'paths':{path:{'post':{'operationId':'approveOperation'}}}},{'approveOperation':rule('POST',path,'control')})


if __name__=='__main__':unittest.main()
