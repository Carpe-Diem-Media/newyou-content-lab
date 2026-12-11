# Lab resources and actions

Generated with `./lab probe run scripts/inventory.exs`. The domain modules expose the workflow commands. Only those modules construct the synthetic internal write actors.

Resource|Table or view|Actions
---|---|---
|`Lab.Content.Article`|`content_articles`|read `read`, create `start_draft`, update `save`|
|`Lab.Content.LocaleSnapshot`|`content_locale_snapshots`|read `read`, create `freeze_locale`|
|`Lab.Content.Version`|`content_versions`|read `read`, create `submit_version`|
|`Lab.Publishing.Entry`|`publishing_entries`|read `read`, create `open_review`, update `review`, update `schedule`, update `cancel`, update `activate`, update `retire`|
|`Lab.Publishing.Event`|`publishing_events`|read `read`, create `record`|
|`Lab.Publishing.Queue`|`editorial_queue`|read `desk`|
|`Lab.Media.Asset`|`media_assets`|read `read`, create `stage`, update `withdraw`, update `interrupt`, update `recover`|
