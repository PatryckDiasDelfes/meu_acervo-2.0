import { ApiProperty } from '@nestjs/swagger';
import { IsBoolean, IsInt, IsString, IsUUID, MaxLength, Min } from 'class-validator';

export class RevisionInput {
  @ApiProperty() @IsUUID() device!: string;
  @ApiProperty() @IsInt() @Min(0) version!: number;
  @ApiProperty() @IsBoolean() archived!: boolean;
  @ApiProperty() @IsString() @MaxLength(120) tag!: string;
  @ApiProperty() @IsString() @MaxLength(120) position!: string;
}
