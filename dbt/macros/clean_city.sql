{% macro clean_city(col) %}
  {%- set pairs = [('á','a'),('à','a'),('â','a'),('ã','a'),('é','e'),('ê','e'),('í','i'),('ó','o'),('ô','o'),('õ','o'),('ú','u'),('ü','u'),('ç','c')] -%}
  {%- set e = 'lower(' ~ col ~ ')' -%}
  {%- for a, b in pairs -%}
    {%- set e = "replace(" ~ e ~ ", '" ~ a ~ "', '" ~ b ~ "')" -%}
  {%- endfor -%}
  {{ e }}
{% endmacro %}