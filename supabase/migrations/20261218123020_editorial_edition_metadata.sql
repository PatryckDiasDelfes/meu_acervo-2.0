alter table catalog.works
  add column subtitle text;

alter table catalog.editions
  add column editorial_format text,
  add column editorial_format_label varchar(80),
  add column volume_number varchar(32),
  add column original_volume_start integer,
  add column original_volume_end integer;

alter table catalog.editions
  add constraint editions_editorial_format_check
  check (
    editorial_format is null or editorial_format in (
      'standard', 'two_in_one', 'three_in_one', 'omnibus',
      'remix', 'special', 'box', 'other'
    )
  ),
  add constraint editions_original_volume_range_check
  check (
    (original_volume_start is null and original_volume_end is null)
    or (
      original_volume_start is not null
      and original_volume_end is not null
      and original_volume_start > 0
      and original_volume_end >= original_volume_start
    )
  );

comment on column catalog.works.subtitle is
  'Subtítulo bibliográfico da obra, independente do título principal.';
comment on column catalog.editions.editorial_format is
  'Formato editorial da edição; null significa ainda não identificado.';
comment on column catalog.editions.editorial_format_label is
  'Rótulo livre para formatos editoriais personalizados.';
comment on column catalog.editions.volume_number is
  'Número da edição comercial, distinto da numeração dos volumes originais.';
comment on column catalog.editions.original_volume_start is
  'Primeiro volume original abrangido por esta edição compilada.';
comment on column catalog.editions.original_volume_end is
  'Último volume original abrangido por esta edição compilada.';
