import { ApiProperty } from '@nestjs/swagger';

export class FeaturedWork {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare author: string;
  @ApiProperty({ type: String, nullable: true }) declare cover: string | null;
  @ApiProperty() declare position: number;
}

export class FeaturedWorkCandidates {
  @ApiProperty({ type: [FeaturedWork] }) declare items: FeaturedWork[];
}
