import { ApiProperty } from '@nestjs/swagger';
import { ArrayMaxSize, ArrayUnique, IsArray, IsUUID } from 'class-validator';

export class FeaturedWorksInput {
  @ApiProperty({
    type: 'array',
    maxItems: 4,
    items: { type: 'string', format: 'uuid' },
  })
  @IsArray()
  @ArrayMaxSize(4)
  @ArrayUnique()
  @IsUUID('all', { each: true })
  workIds!: string[];
}
