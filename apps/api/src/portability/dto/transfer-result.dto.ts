import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

export class TransferCandidate {
  @ApiProperty() declare copyId: string;
  @ApiProperty() declare title: string;
  @ApiProperty() declare editionId: string;
  @ApiProperty({ type: String, nullable: true }) declare isbn: string | null;
  @ApiProperty() declare acervoId: string;
}

export class TransferPossibleMatch {
  @ApiProperty() declare sourceId: string;
  @ApiProperty() declare sourceTitle: string;
  @ApiProperty({ type: [TransferCandidate] })
  declare candidates: TransferCandidate[];
}

export class TransferResult {
  @ApiPropertyOptional({ type: 'object', additionalProperties: { type: 'string', format: 'uuid' } })
  declare copyIds?: Record<string, string>;

  @ApiProperty() declare newItems: number;
  @ApiProperty() declare existingItems: number;
  @ApiProperty({
    description: 'Exemplares de mesma edição encontrados para revisão; não são descartados.',
  })
  declare possibleMatches: number;
  @ApiProperty({ type: [TransferPossibleMatch] })
  declare possibleMatchItems: TransferPossibleMatch[];
}
