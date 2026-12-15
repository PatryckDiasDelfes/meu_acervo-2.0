import { ApiProperty } from '@nestjs/swagger';

export class TransferResult {
  @ApiProperty() declare newItems: number;
  @ApiProperty() declare existingItems: number;
  @ApiProperty({
    description: 'Exemplares de mesma edição encontrados para revisão; não são descartados.',
  })
  declare possibleMatches: number;
}
