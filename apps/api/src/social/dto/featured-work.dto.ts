import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

export class FeaturedWork {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare author: string;
  @ApiPropertyOptional({ type: String, nullable: true, format: 'uuid' }) declare editionId?: string | null;
  @ApiPropertyOptional({ type: String, nullable: true }) declare isbn?: string | null;
  @ApiPropertyOptional({ type: Boolean, nullable: true }) declare externalCover?: boolean | null;
  @ApiProperty() declare position: number;
}

export class FeaturedWorkCandidate {
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare author: string;
  @ApiPropertyOptional({ type: String, nullable: true, format: 'uuid' }) declare editionId?: string | null;
  @ApiPropertyOptional({ type: String, nullable: true }) declare isbn?: string | null;
  @ApiPropertyOptional({ type: Boolean, nullable: true }) declare externalCover?: boolean | null;
}

export class FeaturedWorkCandidates {
  @ApiProperty({ type: [FeaturedWorkCandidate] }) declare items: FeaturedWorkCandidate[];
}

export class FeaturedWorks {
  @ApiProperty({ type: [FeaturedWork] }) declare items: FeaturedWork[];
}
