-- A removed shelf releases its locations. The copies remain in their acervo.
alter table collection.copy_locations
  drop constraint copy_locations_shelf_id_owner_id_fkey,
  add constraint copy_locations_shelf_id_owner_id_fkey
    foreign key (shelf_id, owner_id)
    references collection.shelves(id, owner_id) on delete cascade;

grant delete on collection.shelves to meu_acervo_api;
