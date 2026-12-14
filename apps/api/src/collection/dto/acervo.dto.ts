import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

export class Acervo {
  @ApiPropertyOptional({type:String}) declare revision?: string;
  @ApiProperty({ format: 'uuid' }) declare id: string;
  @ApiProperty() declare name: string;
}
