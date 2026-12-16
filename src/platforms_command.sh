json=$(hasheous_api GET "/Lookup/Platforms$(hasheous_query PageNumber "${args[--page]}" PageSize "${args[--take]}")")
hasheous_table "$json" '
  ["ID", "NAME", "METADATA"],
  (.objects[] | [.id, .name, sources])'
hasheous_footer "$json" page_footer
