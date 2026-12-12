-- Expand discovery coverage using official national and Tamil Nadu source directories.
-- All records remain inactive/disabled until terms, robots, technical access and authority are reviewed.
with source_rows(name, authority_name, base_url, source_type, government_level, state_code, terms_url, access_notes) as (
  values
    ('India.gov.in - Government Schemes Directory','National Portal of India','https://www.india.gov.in/my-government/schemes','website','central',null,'https://www.india.gov.in/','Official national scheme directory. Review access terms and robots before automated collection.'),
    ('India.gov.in - National Portal and Government Services','National Portal of India','https://www.india.gov.in/','website','central',null,'https://www.india.gov.in/','National portal directory covering schemes, online services and government information. Directory only; follow department sources for authoritative details.'),
    ('Integrated Government Online Directory - India','National Informatics Centre','https://igod.gov.in/','website','central',null,'https://igod.gov.in/','Official government organisation directory for discovering central/state departments and authoritative source URLs.'),
    ('myScheme - National Scheme Marketplace','NeGD / MeitY','https://www.myscheme.gov.in/','other','central',null,'https://www.myscheme.gov.in/terms','REFERENCE ONLY. myScheme terms prohibit automated scraping/monitoring/copying without written authorization. Do not configure an automated endpoint unless written permission is obtained.'),
    ('PIB - Press Releases RSS','Press Information Bureau, Government of India','https://pib.gov.in/RssMain.aspx?ModId=6&Lang=1&Regid=1','rss','central',null,'https://www.pib.gov.in/','Official RSS feed for government announcements. Review feed terms and permitted reuse before enabling.'),
    ('Tamil Nadu Government - Scheme Directory','Government of Tamil Nadu','https://www.tn.gov.in/schemes.php','website','state','TN','https://www.tn.gov.in/','Official department-wise scheme index. Directory is a discovery source; verify each scheme at its responsible department.'),
    ('Tamil Nadu Government - A to Z Scheme Directory','Government of Tamil Nadu','https://www.tn.gov.in/scheme_wise.php','website','state','TN','https://www.tn.gov.in/','Official alphabetical scheme index, including long-running benefits. Check terms/robots and avoid assuming listed schemes are currently open.'),
    ('Tamil Nadu Government - Beneficiary-wise Scheme Directory','Government of Tamil Nadu','https://www.tn.gov.in/scheme_beneficiarywise.php','website','state','TN','https://www.tn.gov.in/','Official beneficiary-oriented scheme index covering groups including students, farmers, senior citizens, widows and persons with disabilities.'),
    ('Tamil Nadu Government - Services Directory','Government of Tamil Nadu','https://www.tn.gov.in/services.php','website','state','TN','https://www.tn.gov.in/','Official department-wise public services directory. Distinguish ongoing services from time-limited schemes.'),
    ('Tamil Nadu Government - Main Portal and Announcements','Government of Tamil Nadu','https://www.tn.gov.in/','website','state','TN','https://www.tn.gov.in/','Official portal for GOs, policy notes, announcements, press releases, forms and department links.'),
    ('Tamil Nadu NIC - Government Websites Directory','National Informatics Centre, Tamil Nadu','https://tn.nic.in/publication/list-of-websites/','website','state','TN','https://tn.nic.in/','Official directory of Tamil Nadu government websites; use to discover department and board sources.'),
    ('Tamil Nadu IGOD - Department Directory','National Informatics Centre','https://igod.gov.in/sg/TN/E003/organizations','website','state','TN','https://igod.gov.in/','Directory of Tamil Nadu government departments and organisations; use to expand department-level source coverage.')
),
inserted_sources as (
  insert into public.official_sources(name, authority_name, base_url, source_type, government_level, state_code, terms_url, access_notes, is_active)
  select s.name, s.authority_name, s.base_url, s.source_type, s.government_level, s.state_code, s.terms_url, s.access_notes, false
  from source_rows s
  where not exists (select 1 from public.official_sources existing where existing.base_url = s.base_url)
  returning id, base_url
)
insert into public.source_endpoints(source_id, endpoint_url, collection_method, schedule_minutes, is_enabled)
select os.id, os.base_url,
       case when os.base_url = 'https://pib.gov.in/RssMain.aspx?ModId=6&Lang=1&Regid=1' then 'rss' else 'manual' end,
       1440, false
from public.official_sources os
where os.base_url in (
  'https://www.india.gov.in/my-government/schemes','https://www.india.gov.in/','https://igod.gov.in/',
  'https://www.myscheme.gov.in/','https://pib.gov.in/RssMain.aspx?ModId=6&Lang=1&Regid=1',
  'https://www.tn.gov.in/schemes.php','https://www.tn.gov.in/scheme_wise.php',
  'https://www.tn.gov.in/scheme_beneficiarywise.php','https://www.tn.gov.in/services.php',
  'https://www.tn.gov.in/','https://tn.nic.in/publication/list-of-websites/',
  'https://igod.gov.in/sg/TN/E003/organizations'
)
and not exists (select 1 from public.source_endpoints se where se.source_id=os.id and se.endpoint_url=os.base_url);

-- A separate statement is required so newly inserted source rows are visible to this endpoint insert.
insert into public.source_endpoints(source_id,endpoint_url,collection_method,schedule_minutes,is_enabled)
select s.id,s.base_url,
       case when s.base_url='https://pib.gov.in/RssMain.aspx?ModId=6&Lang=1&Regid=1' then 'rss' else 'manual' end,
       1440,false
from public.official_sources s
where s.base_url in (
 'https://www.india.gov.in/my-government/schemes','https://www.india.gov.in/','https://igod.gov.in/',
 'https://www.myscheme.gov.in/','https://pib.gov.in/RssMain.aspx?ModId=6&Lang=1&Regid=1',
 'https://www.tn.gov.in/schemes.php','https://www.tn.gov.in/scheme_wise.php',
 'https://www.tn.gov.in/scheme_beneficiarywise.php','https://www.tn.gov.in/services.php',
 'https://www.tn.gov.in/','https://tn.nic.in/publication/list-of-websites/',
 'https://igod.gov.in/sg/TN/E003/organizations'
)
and not exists (select 1 from public.source_endpoints e where e.source_id=s.id and e.endpoint_url=s.base_url);

-- myScheme is a reference index, not an authorized scraping target.
update public.source_endpoints se set collection_method='manual', is_enabled=false
from public.official_sources os where se.source_id=os.id and os.base_url='https://www.myscheme.gov.in/';
update public.official_sources set is_active=false,
  access_notes=coalesce(access_notes,'') || ' Automated access prohibited unless written authorization is obtained; use as a manual reference directory only.'
where base_url='https://www.myscheme.gov.in/';
