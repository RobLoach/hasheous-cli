## Used by `validate: fields` in bashly.yml, for lookup --fields.
validate_fields() {
  local field fields

  IFS=, read -r -a fields <<<"$1"
  for field in "${fields[@]}"; do
    field=${field// /}
    case ${field,,} in
      all | platform | publisher | signatures | metadata | attributes) ;;
      *)
        echo "must be a comma-separated list of All, Platform, Publisher, Signatures, Metadata, or Attributes"
        return
        ;;
    esac
  done
}
