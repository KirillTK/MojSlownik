-- Feedback attachments: raise the per-file limit of the private `feedback` bucket from 5 MB to 15 MB
-- (screenshots and video alike). Matches FeedbackLimits in Remember/Services/Feedback/FeedbackDraft.swift.
-- Bucket config only: RLS policies on storage.objects and public.feedback are unchanged.

update storage.buckets
set file_size_limit = 15728640
where id = 'feedback';
