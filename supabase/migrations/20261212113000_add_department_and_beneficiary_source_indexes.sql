-- Add additional official department-level source indexes discovered during coverage research.
-- These remain disabled; directory presence is not proof of active eligibility or open applications.
with source_rows(name, authority_name, base_url, source_type, government_level, state_code, terms_url, access_notes) as (
  values
    ('India.gov.in - Benefits and Social Development','National Portal of India','https://www.india.gov.in/category/benefits-social-development','website','central',null,'https://www.india.gov.in/','Official category directory for senior citizens, persons with disabilities, women and children, minorities, grants and subsidies. Use for discovery, verify at issuing department.'),
    ('myScheme - Search and Scheme Catalogue','NeGD / MeitY','https://search.myscheme.gov.in/','other','central',null,'https://www.myscheme.gov.in/terms','REFERENCE ONLY. Do not scrape, crawl, monitor or copy without written authorization. Human-reviewed discovery reference only.'),
    ('Ministry of MSME - My MSME Scheme List','Ministry of Micro, Small and Medium Enterprises','https://my.msme.gov.in/mymsme/Scheme.aspx','website','central',null,'https://msme.gov.in/','Official MSME ministry scheme list and guidelines. Review robots, terms and document reuse before automated collection.'),
    ('Tamil Nadu Adi Dravidar Welfare - Schemes','Directorate of Adi Dravidar Welfare, Tamil Nadu','https://tnadw.tn.gov.in/schemes','website','state','TN','https://tnadw.tn.gov.in/','Official department scheme details, including ongoing and newly announced benefits. Verify current year, beneficiary and district applicability.'),
    ('Tamil Nadu Differently Abled Welfare - Social Security Schemes','Commissionerate for Welfare of the Differently Abled, Tamil Nadu','https://www.scd.tn.gov.in/tn_welfare.php','website','state','TN','https://www.scd.tn.gov.in/','Official welfare-board/social-security scheme information. Confirm current status with department before publication.'),
    ('Tamil Nadu Rights - Social Protection Delivery System','Government of Tamil Nadu','https://tnrights.tn.gov.in/','other','state','TN','https://tnrights.tn.gov.in/','Official portal currently states Phase-1 access is enabled for designated departmental and service-centre users; public modules are still being enabled. Do not automate or infer public access. Monitor for public release only.')
),
ins as (
  insert into public.official_sources(name,authority_name,base_url,source_type,government_level,state_code,terms_url,access_notes,is_active)
  select s.name,s.authority_name,s.base_url,s.source_type,s.government_level,s.state_code,s.terms_url,s.access_notes,false
  from source_rows s
  where not exists (select 1 from public.official_sources x where x.base_url=s.base_url)
  returning id,base_url
)
insert into public.source_endpoints(source_id,endpoint_url,collection_method,schedule_minutes,is_enabled)
select s.id,s.base_url,'manual',1440,false
from public.official_sources s
where s.base_url in (
 'https://www.india.gov.in/category/benefits-social-development',
 'https://search.myscheme.gov.in/',
 'https://my.msme.gov.in/mymsme/Scheme.aspx',
 'https://tnadw.tn.gov.in/schemes',
 'https://www.scd.tn.gov.in/tn_welfare.php',
 'https://tnrights.tn.gov.in/'
)
and not exists (select 1 from public.source_endpoints e where e.source_id=s.id and e.endpoint_url=s.base_url);

-- Separate statement ensures the just-inserted sources are visible here.
insert into public.source_endpoints(source_id,endpoint_url,collection_method,schedule_minutes,is_enabled)
select s.id,s.base_url,'manual',1440,false
from public.official_sources s
where s.base_url in (
 'https://www.india.gov.in/category/benefits-social-development',
 'https://search.myscheme.gov.in/',
 'https://my.msme.gov.in/mymsme/Scheme.aspx',
 'https://tnadw.tn.gov.in/schemes',
 'https://www.scd.tn.gov.in/tn_welfare.php',
 'https://tnrights.tn.gov.in/'
)
and not exists (select 1 from public.source_endpoints e where e.source_id=s.id and e.endpoint_url=s.base_url);

update public.official_sources
set is_active=false,
    access_notes=coalesce(access_notes,'') || ' Automated access must not be enabled without written authorization and a fresh terms/robots review.'
where base_url in ('https://search.myscheme.gov.in/','https://www.india.gov.in/category/benefits-social-development');
update public.source_endpoints e set collection_method='manual',is_enabled=false
from public.official_sources s
where e.source_id=s.id and s.base_url in ('https://search.myscheme.gov.in/','https://tnrights.tn.gov.in/');


-- High-value official indexes for discovering additional Tamil Nadu departments,
-- announcements, government orders, policies, forms and national ministries.
insert into public.official_sources(name,authority_name,base_url,source_type,government_level,state_code,terms_url,access_notes,is_active)
select v.name,v.authority,v.url,v.kind,v.level,v.state_code,v.terms,v.notes,false
from (values
 ('Tamil Nadu - Full Department Directory','Government of Tamil Nadu','https://www.tn.gov.in/cont_dir_department_list.php','website','state','TN','https://www.tn.gov.in/','Official full list of state departments; use as a discovery index to avoid missing smaller departments.'),
 ('Tamil Nadu - Department Announcements Index','Government of Tamil Nadu','https://www.tn.gov.in/anndept_list.php','website','state','TN','https://www.tn.gov.in/','Department-wise announcements; may reveal new benefits, temporary services, deadline changes and policy updates.'),
 ('Tamil Nadu - Department Policy Notes and Performance Budgets','Government of Tamil Nadu','https://www.tn.gov.in/document_dept_list.php?cate_name=YWxs','website','state','TN','https://www.tn.gov.in/','Department policy notes and performance budgets; useful for identifying ongoing programmes and official policy context.'),
 ('Tamil Nadu - Department Forms Directory','Government of Tamil Nadu','https://www.tn.gov.in/formdept_list.php','website','state','TN','https://www.tn.gov.in/','Official application and service forms directory; identify year-round services and application documents.'),
 ('Tamil Nadu - Contact Directory and Head of Departments','Government of Tamil Nadu','https://www.tn.gov.in/contact_directory.php','website','state','TN','https://www.tn.gov.in/','Official department, head-of-department and district collector directory; supports authority verification and district source expansion.'),
 ('Tamil Nadu - Rules and Regulations by Department','Government of Tamil Nadu','https://www.tn.gov.in/rules.php','website','state','TN','https://www.tn.gov.in/','Department-wise rules and regulations; supports eligibility, benefit and service-rule change detection.'),
 ('India - Union Government Ministries and Departments Directory','Integrated Government Online Directory','https://igod.gov.in/ug/categories','website','central',null,'https://igod.gov.in/','Official directory lists Union ministries and departments. Use it to expand source coverage across all portfolios, not only prominent schemes.')
) as v(name,authority,url,kind,level,state_code,terms,notes)
where not exists (select 1 from public.official_sources s where s.base_url=v.url);

insert into public.source_endpoints(source_id,endpoint_url,collection_method,schedule_minutes,is_enabled)
select s.id,s.base_url,'manual',1440,false
from public.official_sources s
where s.base_url in (
 'https://www.tn.gov.in/cont_dir_department_list.php',
 'https://www.tn.gov.in/anndept_list.php',
 'https://www.tn.gov.in/document_dept_list.php?cate_name=YWxs',
 'https://www.tn.gov.in/formdept_list.php',
 'https://www.tn.gov.in/contact_directory.php',
 'https://www.tn.gov.in/rules.php',
 'https://igod.gov.in/ug/categories'
)
and not exists (select 1 from public.source_endpoints e where e.source_id=s.id and e.endpoint_url=s.base_url);
