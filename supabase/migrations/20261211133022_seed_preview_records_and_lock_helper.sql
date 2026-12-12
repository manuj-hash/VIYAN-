revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
insert into public.opportunities
(slug,title,summary,description,category_id,opportunity_type,government_level,publication_status,reliability_status,lifecycle_status,beneficiary_summary,search_keywords,metadata)
select v.slug,v.title,v.summary,v.description,c.id,v.opportunity_type,v.government_level,'published','not_confirmed','upcoming',v.beneficiary_summary,
array[v.title,v.category_slug],jsonb_build_object('demo_record',true,'notice','Illustrative record only. Not an official opportunity.')
from (values
('demo-student-support','DEMO — Student education support','Illustrative record for testing the discovery, detail and bookmark features.','This is not a real scheme listing. It exists only to demonstrate the application workflow. No eligibility, benefit, deadline or application claim is being made.','students','scheme','central','Students testing the preview'),
('demo-farmer-support','DEMO — Farmer equipment assistance','Illustrative agriculture listing for testing category filters and detail views.','This is not a real scheme listing. It exists only to demonstrate the application workflow.','agriculture','benefit','state','Farmers testing the preview'),
('demo-skills','DEMO — Skill development programme','Illustrative employment listing for testing search and tracking.','This is not a real scheme listing. It exists only to demonstrate the application workflow.','employment','scheme','central','Job seekers testing the preview'),
('demo-msme','DEMO — Small business assistance','Illustrative business listing for testing save and track actions.','This is not a real scheme listing. It exists only to demonstrate the application workflow.','business','scheme','state','Small business owners testing the preview'),
('demo-citizen-service','DEMO — Citizen service access point','Illustrative service listing for testing location filters and details.','This is not a real service centre listing. It exists only to demonstrate the application workflow.','public-services','service_centre','district','Residents testing the preview')
) as v(slug,title,summary,description,category_slug,opportunity_type,government_level,beneficiary_summary)
join public.categories c on c.slug=v.category_slug
on conflict (slug) do nothing;
