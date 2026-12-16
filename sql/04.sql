INSERT INTO kesplus_base.kesplus_module_restful
 (id,parent_id,path,title,method,return_type,source_type,auth_status,full_path,module_id,tenant_id,sys_api,enabled,app_id,api_version,obj_type,params,is_anonymous,sql_content,create_time,service_code,create_by,dept_id,responsible_person,show_sort)
 SELECT 'jiashi_api_action','0','/jiashi/action','嘉食记业务','POST','JSON','SQL',1,'/system/jiashi/action',module_id,tenant_id,0,1,app_id,'1.0.0','obj','[{"paramId": "paramId-0", "paramName": "payload", "paramType": "IN", "dataType": "VARCHAR", "required": 0}]'::jsonb,0,'SELECT jiashi.api(#{payload}) AS result',current_timestamp,service_code,create_by,dept_id,responsible_person,0
 FROM kesplus_base.kesplus_module_restful WHERE id='labshare_whoami'
 AND NOT EXISTS(SELECT 1 FROM kesplus_base.kesplus_module_restful WHERE id='jiashi_api_action');
 UPDATE kesplus_base.kesplus_module_restful SET path='/jiashi/action',full_path='/system/jiashi/action',sql_content='SELECT jiashi.api(#{payload}) AS result',params='[{"paramId": "paramId-0", "paramName": "payload", "paramType": "IN", "dataType": "VARCHAR", "required": 0}]'::jsonb,auth_status=1,is_anonymous=0,return_type='JSON',method='POST',service_code='system',create_by='546508b9842c4e3698a1f2d3ae6fa917',dept_id='1',responsible_person='546508b9842c4e3698a1f2d3ae6fa917',show_sort=0 WHERE id='jiashi_api_action';
 INSERT INTO kesplus_base.kesplus_module_permission
 (id,module_code,name,code,obj_type,parent_id,status,module_id,create_time)
 SELECT 'js_p_action',module_code,'嘉食记业务','jiashi/action:POST:system',obj_type,parent_id,status,module_id,current_timestamp
 FROM kesplus_base.kesplus_module_permission WHERE id='labshare_perm_whoami'
 AND NOT EXISTS(SELECT 1 FROM kesplus_base.kesplus_module_permission WHERE id='js_p_action');
 INSERT INTO kesplus_base.kesplus_module_restful_permission
 (id,module_id,tenant_id,restful_id,permission_id,create_time)
 SELECT 'js_rp_action',module_id,tenant_id,'jiashi_api_action','js_p_action',current_timestamp
 FROM kesplus_base.kesplus_module_restful_permission WHERE restful_id='labshare_whoami'
 AND NOT EXISTS(SELECT 1 FROM kesplus_base.kesplus_module_restful_permission WHERE restful_id='jiashi_api_action');
 INSERT INTO kesplus_base.kesplus_module_role_permission
 (id,role_id,permission_id,module_id,create_time,create_by)
 SELECT 'js_ap_action',(SELECT id FROM kesplus_base.kesplus_base_role WHERE code='appAdmin' LIMIT 1),'js_p_action',module_id,current_timestamp,create_by
 FROM kesplus_base.kesplus_module_role_permission WHERE id='labshare_roleperm_whoami'
 AND NOT EXISTS(SELECT 1 FROM kesplus_base.kesplus_module_role_permission WHERE id='js_ap_action');
 
INSERT INTO kesplus_base.kesplus_module_role_permission
  (id,role_id,permission_id,module_id,create_time,create_by)
  SELECT 'js_sp_action',(SELECT id FROM kesplus_base.kesplus_base_role WHERE code='labStudent' LIMIT 1),'js_p_action',module_id,current_timestamp,create_by
  FROM kesplus_base.kesplus_module_role_permission WHERE id='labshare_roleperm_whoami'
  AND NOT EXISTS(SELECT 1 FROM kesplus_base.kesplus_module_role_permission WHERE id='js_sp_action');
  