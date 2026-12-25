import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsISO8601, IsOptional, Matches } from 'class-validator';

export class ReadingDay {
  @ApiProperty({ format: 'date' })
  @IsISO8601({ strict: true })
  @Matches(/^\\d{4}-\\d{2}-\\d{2}$/)
  day!: string;

  @ApiPropertyOptional({ format: 'date', description: 'Início inclusivo do intervalo do calendário.' })
  @IsOptional()
  @IsISO8601({ strict: true })
  @Matches(/^\\d{4}-\\d{2}-\\d{2}$/)
  from?: string;

  @ApiPropertyOptional({ format: 'date', description: 'Fim inclusivo do intervalo do calendário.' })
  @IsOptional()
  @IsISO8601({ strict: true })
  @Matches(/^\\d{4}-\\d{2}-\\d{2}$/)
  to?: string;
}
